import SwiftUI
import SwiftData

// IMPORT FLOW STATE MACHINE:
//
//   .ready ──(user picks folder/files)──▶ .importing
//     │                                        │
//     │                              (all batches done)
//     │                                        │
//     │                                        ▼
//     │                                   .celebration
//     │                                        │
//     │                                  (auto or tap)
//     │                                        │
//     │                                        ▼
//     └────────────────────────────────▶  .browsing

enum ImportPhase: Equatable {
    case ready
    case importing
    case celebration
    case browsing
}

@Observable
@MainActor
final class ImportViewModel {
    var phase: ImportPhase = .ready
    var errorMessage: String?
    var parsedNotes: [ParsedNote] = []
    var totalCategorized: Int = 0

    let treeViewModel = TreeViewModel()

    private var noteCategorizationMap: [Int: UUID] = [:]

    // MARK: - Unified import (auto-detects folders vs files)

    func importURLs(_ urls: [URL], modelContext: ModelContext) async {
        let parser = MarkdownParser()
        var notes: [ParsedNote] = []

        for url in urls {
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }

            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                // It's a folder — parse all .md files inside
                if let dirNotes = try? parser.parseDirectory(at: url) {
                    notes.append(contentsOf: dirNotes)
                }
            } else {
                // It's a file — parse it directly
                if let note = try? parser.parseFile(at: url) {
                    notes.append(note)
                }
            }
        }

        guard !notes.isEmpty else {
            errorMessage = "No Markdown files found. Make sure you selected .md files or a folder containing them."
            return
        }

        parsedNotes = notes
        await runCategorization(modelContext: modelContext)
    }

    // MARK: - Add a new note

    func addNote(title: String, body: String, modelContext: ModelContext) {
        let entry = NoteEntry(
            sourceFilename: "manual-\(UUID().uuidString.prefix(8)).md",
            title: title.isEmpty ? "Untitled" : title,
            body: body
        )

        // Categorize locally
        let parsed = ParsedNote(title: entry.title, body: body, sourceFilename: entry.sourceFilename, originalCreatedAt: nil)
        let categorizer = LocalCategorizer()
        let path = categorizer.categorizeOne(parsed)

        // Find or create the category in SwiftData
        let category = findOrCreateCategory(path: path, modelContext: modelContext)
        entry.category = category

        modelContext.insert(entry)
        try? modelContext.save()
    }

    func skipToBrowsing() {
        phase = .browsing
    }

    /// Rebuild tree from SwiftData on return visits (when TreeViewModel is empty but DB has data)
    func rebuildTreeFromDatabase(categories: [CategoryNode]) {
        guard treeViewModel.roots.isEmpty && !categories.isEmpty else { return }

        let roots = categories.filter { $0.parent == nil }

        func buildTreeNode(_ category: CategoryNode) -> CategoryTreeStore.TreeNode {
            var node = CategoryTreeStore.TreeNode(name: category.name, depth: category.depth)
            // Preserve the SwiftData ID so note filtering works
            node = CategoryTreeStore.TreeNode(name: category.name, depth: category.depth)
            node.noteCount = category.notes.count
            node.children = category.children
                .sorted(by: { $0.sortOrder < $1.sortOrder })
                .map { buildTreeNode($0) }
            return node
        }

        // We need TreeNode to allow setting ID — but it generates its own.
        // Instead, build TreeNodeState directly.
        func buildState(_ category: CategoryNode) -> TreeNodeState {
            TreeNodeState(
                id: category.id,
                name: category.name,
                depth: category.depth,
                noteCount: category.notes.count,
                children: category.children
                    .sorted(by: { $0.sortOrder < $1.sortOrder })
                    .map { buildState($0) },
                isExpanded: true,
                isNew: false
            )
        }

        treeViewModel.roots = roots
            .sorted(by: { $0.sortOrder < $1.sortOrder })
            .map { buildState($0) }
        treeViewModel.phase = .complete
        phase = .browsing
    }

    // MARK: - Core categorization pipeline

    private func runCategorization(modelContext: ModelContext) async {
        treeViewModel.totalNotes = parsedNotes.count
        noteCategorizationMap = [:]
        phase = .importing
        errorMessage = nil

        let categorizer = LocalCategorizer()
        await categorizer.categorize(notes: parsedNotes) { [weak self] batchResult, treeSnapshot in
            guard let self else { return }
            await MainActor.run {
                for note in batchResult.notes {
                    if let nodeID = self.findNodeID(named: note.categoryPath, in: treeSnapshot) {
                        self.noteCategorizationMap[note.noteIndex] = nodeID
                    }
                }

                let processed = (batchResult.batchIndex + 1) * 20
                self.totalCategorized = min(processed, self.parsedNotes.count)
                self.treeViewModel.updateFromSnapshot(treeSnapshot, notesProcessed: self.totalCategorized)
            }
        }

        saveToPersistence(modelContext: modelContext)
        treeViewModel.markComplete()
        phase = .celebration

        try? await Task.sleep(for: .seconds(3))
        if phase == .celebration {
            phase = .browsing
        }
    }

    // MARK: - Helpers

    private func findNodeID(named path: [String], in roots: [CategoryTreeStore.TreeNode]) -> UUID? {
        var nodes = roots
        var found: CategoryTreeStore.TreeNode?
        for name in path {
            guard let node = nodes.first(where: { $0.name.lowercased() == name.lowercased() }) else {
                return found?.id
            }
            found = node
            nodes = node.children
        }
        return found?.id
    }

    private func findOrCreateCategory(path: [String], modelContext: ModelContext) -> CategoryNode? {
        guard !path.isEmpty else { return nil }

        // Try to find existing category chain
        let descriptor = FetchDescriptor<CategoryNode>()
        let allCategories = (try? modelContext.fetch(descriptor)) ?? []

        var parent: CategoryNode? = nil
        for (depth, name) in path.enumerated() {
            if let existing = allCategories.first(where: {
                $0.name.lowercased() == name.lowercased() && $0.depth == depth && $0.parent?.id == parent?.id
            }) {
                parent = existing
            } else {
                let newCategory = CategoryNode(name: name, depth: depth, parent: parent)
                modelContext.insert(newCategory)
                parent = newCategory
            }
        }

        return parent
    }

    // MARK: - Persistence

    private func saveToPersistence(modelContext: ModelContext) {
        let treeRoots = treeViewModel.roots
        var categoryMap: [UUID: CategoryNode] = [:]

        func createCategoryNodes(_ nodes: [TreeNodeState], parent: CategoryNode?) {
            for node in nodes {
                let category = CategoryNode(name: node.name, depth: node.depth, parent: parent)
                category.id = node.id
                modelContext.insert(category)
                categoryMap[node.id] = category
                createCategoryNodes(node.children, parent: category)
            }
        }
        createCategoryNodes(treeRoots, parent: nil)

        for (index, note) in parsedNotes.enumerated() {
            let entry = NoteEntry(
                sourceFilename: note.sourceFilename,
                title: note.title,
                body: note.body,
                originalCreatedAt: note.originalCreatedAt
            )

            if let categoryNodeID = noteCategorizationMap[index],
               let category = categoryMap[categoryNodeID] {
                entry.category = category
            }

            modelContext.insert(entry)
        }

        try? modelContext.save()
    }
}
