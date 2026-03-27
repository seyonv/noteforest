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

    // Maps noteIndex → category node ID (built during categorization)
    private var noteCategorizationMap: [Int: UUID] = [:]

    // MARK: - Import from directory

    func importFromDirectory(_ url: URL, modelContext: ModelContext) async {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        let parser = MarkdownParser()
        do {
            parsedNotes = try parser.parseDirectory(at: url)
        } catch {
            errorMessage = "Failed to read notes: \(error.localizedDescription)"
            return
        }

        guard !parsedNotes.isEmpty else {
            errorMessage = "No Markdown files found in this folder. Make sure you exported from Apple Notes as Markdown."
            return
        }

        await runCategorization(modelContext: modelContext)
    }

    // MARK: - Import individual files

    func importFiles(_ urls: [URL], modelContext: ModelContext) async {
        let parser = MarkdownParser()
        var notes: [ParsedNote] = []

        for url in urls {
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }

            if let note = try? parser.parseFile(at: url) {
                notes.append(note)
            }
        }

        guard !notes.isEmpty else {
            errorMessage = "No valid Markdown files found. Make sure you selected .md files."
            return
        }

        parsedNotes = notes
        await runCategorization(modelContext: modelContext)
    }

    func skipToBrowsing() {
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
                // Track which note got which category
                for note in batchResult.notes {
                    if let lastPathComponent = note.categoryPath.last {
                        // Find the leaf node ID in the snapshot
                        if let nodeID = self.findNodeID(named: note.categoryPath, in: treeSnapshot) {
                            self.noteCategorizationMap[note.noteIndex] = nodeID
                        }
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

    // MARK: - Find node ID by walking a category path in the tree snapshot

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

    // MARK: - Persistence

    private func saveToPersistence(modelContext: ModelContext) {
        let treeRoots = treeViewModel.roots
        var categoryMap: [UUID: CategoryNode] = [:]

        // Create category nodes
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

        // Create note entries WITH category assignment
        for (index, note) in parsedNotes.enumerated() {
            let entry = NoteEntry(
                sourceFilename: note.sourceFilename,
                title: note.title,
                body: note.body,
                originalCreatedAt: note.originalCreatedAt
            )

            // Link note to its category
            if let categoryNodeID = noteCategorizationMap[index],
               let category = categoryMap[categoryNodeID] {
                entry.category = category
            }

            modelContext.insert(entry)
        }

        try? modelContext.save()
    }
}
