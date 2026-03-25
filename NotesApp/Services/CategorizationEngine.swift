import Foundation

// CATEGORIZATION PIPELINE (Two-Pass):
//
//   [ParsedNote] (835 notes)
//       │
//       ▼
//   PASS 1: Build Taxonomy (single API call)
//       │  Send all note titles → Claude
//       │  Response: hierarchical category tree
//       │
//       │  FALLBACK: if Pass 1 fails, switch to
//       │  incremental mode (categorize one-by-one)
//       │
//       ▼
//   PASS 2: Assign Notes to Categories (batched, parallel)
//       │  Split notes into batches of 20
//       │  4 concurrent TaskGroup workers
//       │  Each batch: send titles + previews + taxonomy → Claude
//       │  Response: category path per note
//       │
//       ├── onBatchComplete callback → UI animation
//       │
//       ▼
//   Done: all notes assigned to categories

struct CategorizedNote: Sendable {
    let noteIndex: Int
    let categoryPath: [String]
}

struct BatchResult: Sendable {
    let notes: [CategorizedNote]
    let batchIndex: Int
    let totalBatches: Int
}

actor CategorizationEngine {
    private let client = ClaudeAPIClient()
    private let treeStore = CategoryTreeStore()
    private let batchSize = 20
    private let maxConcurrent = 4

    // MARK: - Public API

    func categorize(
        notes: [ParsedNote],
        apiKey: String,
        onBatchComplete: @Sendable @escaping (BatchResult, [CategoryTreeStore.TreeNode]) async -> Void
    ) async throws {
        // Pass 1: Build taxonomy from all note titles
        let taxonomy: String
        do {
            taxonomy = try await buildTaxonomy(from: notes, apiKey: apiKey)
        } catch {
            // Fallback: categorize incrementally without a pre-built taxonomy
            try await categorizeIncremental(notes: notes, apiKey: apiKey, onBatchComplete: onBatchComplete)
            return
        }

        // Pass 2: Assign notes to categories in batches
        try await assignNotesToCategories(notes: notes, taxonomy: taxonomy, apiKey: apiKey, onBatchComplete: onBatchComplete)
    }

    func getTreeSnapshot() async -> [CategoryTreeStore.TreeNode] {
        await treeStore.snapshot()
    }

    // MARK: - Pass 1: Build Taxonomy

    private func buildTaxonomy(from notes: [ParsedNote], apiKey: String) async throws -> String {
        let titles = notes.map { $0.title }.joined(separator: "\n")

        let prompt = """
        You are organizing a personal notes collection. Here are all the note titles:

        \(titles)

        Create a hierarchical category taxonomy for these notes. Rules:
        - Max 12 top-level categories
        - Max 3 levels deep (category > sub-category > sub-sub-category)
        - Categories should feel natural and human-readable
        - Use semantic grouping, not keyword matching
        - "pick up milk" goes under "Errands", not "Food > Dairy"

        Return ONLY valid JSON in this format:
        {
          "categories": [
            {
              "name": "Category Name",
              "children": [
                {
                  "name": "Sub-Category",
                  "children": [{"name": "Sub-Sub-Category"}]
                }
              ]
            }
          ]
        }
        """

        return try await client.sendMessage(
            prompt: prompt,
            systemPrompt: "You are a note categorization expert. Return only valid JSON, no other text.",
            apiKey: apiKey,
            maxTokens: 2048
        )
    }

    // MARK: - Pass 2: Assign Notes to Categories

    private func assignNotesToCategories(
        notes: [ParsedNote],
        taxonomy: String,
        apiKey: String,
        onBatchComplete: @Sendable @escaping (BatchResult, [CategoryTreeStore.TreeNode]) async -> Void
    ) async throws {
        let batches = stride(from: 0, to: notes.count, by: batchSize).map { start in
            let end = min(start + batchSize, notes.count)
            return (index: start / batchSize, notes: Array(notes[start..<end]), offset: start)
        }

        let totalBatches = batches.count

        // Process batches with limited concurrency
        try await withThrowingTaskGroup(of: (Int, [CategorizedNote]).self) { group in
            var batchIterator = batches.makeIterator()
            var inFlight = 0

            // Seed initial concurrent tasks
            while inFlight < maxConcurrent, let batch = batchIterator.next() {
                group.addTask { [self] in
                    let result = try await self.categorizeBatch(
                        notes: batch.notes,
                        offset: batch.offset,
                        taxonomy: taxonomy,
                        apiKey: apiKey
                    )
                    return (batch.index, result)
                }
                inFlight += 1
            }

            // Process results and launch new batches
            for try await (batchIndex, categorizedNotes) in group {
                inFlight -= 1

                // Apply results to tree store (serial via actor)
                for note in categorizedNotes {
                    let nodeID = await treeStore.findOrCreatePath(note.categoryPath)
                    await treeStore.incrementNoteCount(for: nodeID)
                }

                let treeSnapshot = await treeStore.snapshot()
                let result = BatchResult(
                    notes: categorizedNotes,
                    batchIndex: batchIndex,
                    totalBatches: totalBatches
                )
                await onBatchComplete(result, treeSnapshot)

                // Launch next batch if available
                if let batch = batchIterator.next() {
                    group.addTask { [self] in
                        let result = try await self.categorizeBatch(
                            notes: batch.notes,
                            offset: batch.offset,
                            taxonomy: taxonomy,
                            apiKey: apiKey
                        )
                        return (batch.index, result)
                    }
                    inFlight += 1
                }
            }
        }
    }

    private func categorizeBatch(
        notes: [ParsedNote],
        offset: Int,
        taxonomy: String,
        apiKey: String
    ) async throws -> [CategorizedNote] {
        let notesList = notes.enumerated().map { (i, note) in
            let preview = String(note.body.prefix(200))
            return "\(i). Title: \"\(note.title)\" | Preview: \"\(preview)\""
        }.joined(separator: "\n")

        let prompt = """
        Given this category taxonomy:
        \(taxonomy)

        Assign each note to the best category path. Return ONLY valid JSON:
        [{"noteIndex": 0, "categoryPath": ["Level1", "Level2", "Level3"]}, ...]

        Notes:
        \(notesList)
        """

        let response = try await client.sendMessage(
            prompt: prompt,
            systemPrompt: "You are a note categorizer. Return only valid JSON array, no other text. Use semantic understanding. Prefer existing categories when the fit is reasonable.",
            apiKey: apiKey,
            maxTokens: 2048
        )

        return parseBatchResponse(response, offset: offset, noteCount: notes.count)
    }

    // MARK: - Fallback: Incremental Categorization

    private func categorizeIncremental(
        notes: [ParsedNote],
        apiKey: String,
        onBatchComplete: @Sendable @escaping (BatchResult, [CategoryTreeStore.TreeNode]) async -> Void
    ) async throws {
        let batches = stride(from: 0, to: notes.count, by: batchSize).map { start in
            let end = min(start + batchSize, notes.count)
            return (index: start / batchSize, notes: Array(notes[start..<end]), offset: start)
        }
        let totalBatches = batches.count

        for batch in batches {
            let currentTree = await treeStore.serializedTree()

            let notesList = batch.notes.enumerated().map { (i, note) in
                let preview = String(note.body.prefix(200))
                return "\(i). Title: \"\(note.title)\" | Preview: \"\(preview)\""
            }.joined(separator: "\n")

            let prompt = """
            You are categorizing personal notes. Here is the existing category tree:
            \(currentTree.isEmpty ? "(empty — create new categories as needed)" : currentTree)

            Assign each note to the best category path (max 4 levels). You may create new categories.
            Return ONLY valid JSON:
            [{"noteIndex": 0, "categoryPath": ["Level1", "Level2"]}, ...]

            Notes:
            \(notesList)
            """

            let response = try await client.sendMessage(
                prompt: prompt,
                systemPrompt: "You are a note categorizer. Return only valid JSON array. Use semantic understanding, not keyword matching.",
                apiKey: apiKey,
                maxTokens: 2048
            )

            let categorizedNotes = parseBatchResponse(response, offset: batch.offset, noteCount: batch.notes.count)

            for note in categorizedNotes {
                let nodeID = await treeStore.findOrCreatePath(note.categoryPath)
                await treeStore.incrementNoteCount(for: nodeID)
            }

            let treeSnapshot = await treeStore.snapshot()
            await onBatchComplete(
                BatchResult(notes: categorizedNotes, batchIndex: batch.index, totalBatches: totalBatches),
                treeSnapshot
            )
        }
    }

    // MARK: - Response Parsing

    private func parseBatchResponse(_ response: String, offset: Int, noteCount: Int) -> [CategorizedNote] {
        // Extract JSON array from response (may have surrounding text)
        guard let jsonStart = response.firstIndex(of: "["),
              let jsonEnd = response.lastIndex(of: "]") else {
            // If we can't parse, assign all to "Other"
            return (0..<noteCount).map { CategorizedNote(noteIndex: offset + $0, categoryPath: ["Other"]) }
        }

        let jsonString = String(response[jsonStart...jsonEnd])
        guard let data = jsonString.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return (0..<noteCount).map { CategorizedNote(noteIndex: offset + $0, categoryPath: ["Other"]) }
        }

        var results: [CategorizedNote] = []
        for item in array {
            guard let noteIndex = item["noteIndex"] as? Int,
                  let categoryPath = item["categoryPath"] as? [String],
                  !categoryPath.isEmpty else {
                continue
            }
            results.append(CategorizedNote(noteIndex: offset + noteIndex, categoryPath: categoryPath))
        }

        // Fill in any notes that weren't in the response
        let assignedIndices = Set(results.map(\.noteIndex))
        for i in 0..<noteCount {
            let globalIndex = offset + i
            if !assignedIndices.contains(globalIndex) {
                results.append(CategorizedNote(noteIndex: globalIndex, categoryPath: ["Other"]))
            }
        }

        return results.sorted(by: { $0.noteIndex < $1.noteIndex })
    }
}
