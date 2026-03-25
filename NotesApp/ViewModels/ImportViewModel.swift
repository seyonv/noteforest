import SwiftUI
import SwiftData

// IMPORT FLOW STATE MACHINE:
//
//   .setup ──(API key entered)──▶ .ready
//     │                              │
//     │                    (user picks folder)
//     │                              │
//     │                              ▼
//     │                         .importing
//     │                              │
//     │                    (all batches done)
//     │                              │
//     │                              ▼
//     │                        .celebration
//     │                              │
//     │                        (auto or tap)
//     │                              │
//     │                              ▼
//     └──────────────────────▶  .browsing

enum ImportPhase: Equatable {
    case setup       // Need API key
    case ready       // Ready to import
    case importing   // Categorization in progress
    case celebration // Import complete, showing stats
    case browsing    // Normal use
}

@Observable
@MainActor
final class ImportViewModel {
    var phase: ImportPhase = .setup
    var errorMessage: String?
    var apiKey: String = ""
    var parsedNotes: [ParsedNote] = []
    var totalCategorized: Int = 0

    let treeViewModel = TreeViewModel()

    private var engine: CategorizationEngine?

    init() {
        if let savedKey = KeychainService.loadAPIKey() {
            apiKey = savedKey
            phase = .ready
        }
    }

    // MARK: - API Key

    func saveAPIKey() {
        guard !apiKey.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        do {
            try KeychainService.saveAPIKey(apiKey.trimmingCharacters(in: .whitespaces))
            phase = .ready
            errorMessage = nil
        } catch {
            errorMessage = "Failed to save API key: \(error.localizedDescription)"
        }
    }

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

        // Run categorization
        let engine = CategorizationEngine()
        self.engine = engine

        do {
            try await engine.categorize(
                notes: parsedNotes,
                apiKey: apiKey
            ) { [weak self] batchResult, treeSnapshot in
                guard let self else { return }
                await MainActor.run {
                    let processed = (batchResult.batchIndex + 1) * 20
                    self.totalCategorized = min(processed, self.parsedNotes.count)
                    self.treeViewModel.updateFromSnapshot(treeSnapshot, notesProcessed: self.totalCategorized)
                }
            }

            // Save to SwiftData
            await MainActor.run {
                saveToPersistence(modelContext: modelContext)
                treeViewModel.markComplete()
                phase = .celebration
            }

            // Auto-transition to browsing after delay
            try? await Task.sleep(for: .seconds(3))
            await MainActor.run {
                if phase == .celebration {
                    phase = .browsing
                }
            }
        } catch {
            await MainActor.run {
                errorMessage = "Import failed: \(error.localizedDescription)"
                if totalCategorized == 0 {
                    phase = .ready
                }
                // If partially done, stay in importing state so user can see partial results
            }
        }
    }

    func skipToBrowsing() {
        phase = .browsing
    }

    // MARK: - Persistence

    private func saveToPersistence(modelContext: ModelContext) {
        // Build category nodes from tree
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

        // Create note entries (we'll need the categorization results from the engine)
        // For now, save notes without category assignment — the tree structure is the main value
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
