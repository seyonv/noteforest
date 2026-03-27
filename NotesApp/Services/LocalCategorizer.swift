import Foundation

// LOCAL CATEGORIZER (no API key needed):
//
// Keyword-based heuristic categorization for testing the UI.
// Simulates the streaming experience with batched results.
// Replace with Claude API for production quality.

struct LocalCategorizer {
    private let batchSize = 20

    func categorize(
        notes: [ParsedNote],
        onBatchComplete: @Sendable @escaping (BatchResult, [CategoryTreeStore.TreeNode]) async -> Void
    ) async {
        let treeStore = CategoryTreeStore()
        let batches = stride(from: 0, to: notes.count, by: batchSize).map { start in
            let end = min(start + batchSize, notes.count)
            return (index: start / batchSize, notes: Array(notes[start..<end]), offset: start)
        }
        let totalBatches = batches.count

        for batch in batches {
            var categorizedNotes: [CategorizedNote] = []

            for (i, note) in batch.notes.enumerated() {
                let path = categorize(note)
                categorizedNotes.append(CategorizedNote(
                    noteIndex: batch.offset + i,
                    categoryPath: path
                ))
            }

            // Apply to tree store
            for note in categorizedNotes {
                let nodeID = await treeStore.findOrCreatePath(note.categoryPath)
                await treeStore.incrementNoteCount(for: nodeID)
            }

            let snapshot = await treeStore.snapshot()
            let result = BatchResult(
                notes: categorizedNotes,
                batchIndex: batch.index,
                totalBatches: totalBatches
            )
            await onBatchComplete(result, snapshot)

            // Simulate processing time for the streaming animation effect
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    /// Categorize a single note (public, for adding new notes)
    func categorizeOne(_ note: ParsedNote) -> [String] {
        categorize(note)
    }

    // MARK: - Keyword-based categorization

    private func categorize(_ note: ParsedNote) -> [String] {
        let text = (note.title + " " + note.body).lowercased()

        // Check each category's keywords — first match wins
        for (category, keywords) in Self.categoryRules {
            if keywords.contains(where: { text.contains($0) }) {
                // Try to find a sub-category
                if let sub = findSubCategory(text, parent: category) {
                    return sub
                }
                return [category]
            }
        }

        return ["Other"]
    }

    private func findSubCategory(_ text: String, parent: String) -> [String]? {
        guard let subRules = Self.subCategoryRules[parent] else { return nil }
        for (sub, keywords) in subRules {
            if keywords.contains(where: { text.contains($0) }) {
                return [parent, sub]
            }
        }
        return nil
    }

    // MARK: - Category rules (keyword → category mapping)

    private static let categoryRules: [(String, [String])] = [
        ("Errands & Tasks", ["pick up", "buy", "call", "schedule", "appointment", "todo", "to-do", "to do", "reminder", "need to", "don't forget", "grocery", "errand"]),
        ("Work", ["meeting", "project", "deadline", "client", "presentation", "email", "office", "work", "sprint", "standup", "quarterly", "review", "feedback"]),
        ("Books & Reading", ["book", "reading", "chapter", "author", "novel", "read", "library", "recommend"]),
        ("Health & Fitness", ["workout", "exercise", "gym", "run", "diet", "health", "doctor", "medicine", "weight", "yoga", "stretch"]),
        ("Food & Cooking", ["recipe", "cook", "restaurant", "dinner", "lunch", "breakfast", "ingredient", "meal"]),
        ("Travel", ["flight", "hotel", "trip", "travel", "vacation", "airport", "passport", "itinerary", "visit"]),
        ("Finance", ["budget", "expense", "invest", "savings", "bank", "tax", "payment", "salary", "money", "price", "cost"]),
        ("Technology", ["code", "programming", "app", "software", "bug", "feature", "api", "database", "server", "deploy", "swift", "python", "javascript"]),
        ("Poker", ["poker", "hand", "flop", "turn", "river", "bet", "raise", "fold", "pot", "blinds", "tournament", "cash game", "bluff"]),
        ("Ideas & Projects", ["idea", "project", "build", "create", "launch", "startup", "brainstorm", "prototype"]),
        ("Personal", ["birthday", "family", "friend", "gift", "relationship", "wedding", "anniversary"]),
        ("Learning", ["learn", "course", "tutorial", "study", "class", "lecture", "practice", "lesson"]),
    ]

    private static let subCategoryRules: [String: [(String, [String])]] = [
        "Books & Reading": [
            ("Fiction", ["novel", "fiction", "story", "fantasy", "sci-fi", "thriller"]),
            ("Non-Fiction", ["non-fiction", "nonfiction", "biography", "history", "science", "self-help", "business"]),
        ],
        "Technology": [
            ("Programming", ["code", "programming", "function", "class", "variable", "debug", "compile"]),
            ("Apps & Tools", ["app", "tool", "software", "chrome", "extension", "plugin"]),
        ],
        "Poker": [
            ("Hand Analysis", ["hand", "flop", "turn", "river", "board", "equity", "range"]),
            ("Strategy", ["strategy", "position", "bluff", "range", "gto", "exploit"]),
        ],
        "Health & Fitness": [
            ("Workouts", ["workout", "exercise", "gym", "sets", "reps", "bench", "squat"]),
            ("Nutrition", ["diet", "calories", "protein", "meal", "supplement"]),
        ],
    ]
}
