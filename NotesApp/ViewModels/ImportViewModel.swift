import SwiftUI
import SwiftData

// IMPORT FLOW STATE MACHINE:
//
//   .ready ──(user picks folder)──▶ .importing
//     │                                 │
//     │                       (all batches done)
//     │                                 │
//     │                                 ▼
//     │                            .celebration
//     │                                 │
//     │                           (auto or tap)
//     │                                 │
//     │                                 ▼
//     └─────────────────────────▶  .browsing

enum ImportPhase: Equatable {
    case ready       // Ready to import
    case importing   // Categorization in progress
    case celebration // Import complete, showing stats
    case browsing    // Normal use
}

@Observable
@MainActor
final class ImportViewModel {
    var phase: ImportPhase = .ready
    var errorMessage: String?
    var parsedNotes: [ParsedNote] = []
    var totalCategorized: Int = 0

    let treeViewModel = TreeViewModel()

    // MARK: - Import

    func importFromDirectory(_ url: URL, modelContext: ModelContext) async {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }

        // Parse markdown files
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

        treeViewModel.totalNotes = parsedNotes.count
        phase = .importing
        errorMessage = nil

        // Use local categorizer for testing (no API key needed)
        let categorizer = LocalCategorizer()
        await categorizer.categorize(notes: parsedNotes) { [weak self] batchResult, treeSnapshot in
            guard let self else { return }
            await MainActor.run {
                let processed = (batchResult.batchIndex + 1) * 20
                self.totalCategorized = min(processed, self.parsedNotes.count)
                self.treeViewModel.updateFromSnapshot(treeSnapshot, notesProcessed: self.totalCategorized)
            }
        }

        // Save to SwiftData
        saveToPersistence(modelContext: modelContext)
        treeViewModel.markComplete()
        phase = .celebration

        // Auto-transition to browsing after delay
        try? await Task.sleep(for: .seconds(3))
        if phase == .celebration {
            phase = .browsing
        }
    }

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
        treeViewModel.totalNotes = parsedNotes.count
        phase = .importing
        errorMessage = nil

        let categorizer = LocalCategorizer()
        await categorizer.categorize(notes: parsedNotes) { [weak self] batchResult, treeSnapshot in
            guard let self else { return }
            await MainActor.run {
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

    func skipToBrowsing() {
        phase = .browsing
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

        for note in parsedNotes {
            let entry = NoteEntry(
                sourceFilename: note.sourceFilename,
                title: note.title,
                body: note.body,
                originalCreatedAt: note.originalCreatedAt
            )
            modelContext.insert(entry)
        }

        try? modelContext.save()
    }
}
