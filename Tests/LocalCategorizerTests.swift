import Foundation
import Testing

@Test func categorizeErrand() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Errands", body: "Pick up dry cleaning", sourceFilename: "errands.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path.first == "Errands & Tasks")
}

@Test func categorizePokerHand() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Poker Session", body: "Flopped a set on the turn, villain bet the pot", sourceFilename: "poker.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path.first == "Poker")
}

@Test func categorizePokerSubCategory() {
    let categorizer = LocalCategorizer()
    // Use clear poker keywords in the title to trigger Poker category
    let note = ParsedNote(title: "Poker Hand Review", body: "Board was K-Q-7 on the flop, I had pocket queens", sourceFilename: "hand.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path.count >= 2)
    #expect(path.first == "Poker")
    #expect(path[1] == "Hand Analysis")
}

@Test func categorizeBook() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Reading List", body: "Recommend reading Atomic Habits, great book", sourceFilename: "books.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path.first == "Books & Reading")
}

@Test func uncategorizedGoesToOther() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Random", body: "Some completely random text with no keywords", sourceFilename: "random.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path == ["Other"])
}

@Test func batchCategorizationProducesCallbacks() async {
    let categorizer = LocalCategorizer()
    let notes = (0..<25).map { i in
        ParsedNote(title: "Note \(i)", body: "Pick up item \(i)", sourceFilename: "note\(i).md", originalCreatedAt: nil)
    }

    var callbackCount = 0
    await categorizer.categorize(notes: notes) { _, _ in
        callbackCount += 1
    }

    // 25 notes / 20 batch size = 2 batches
    #expect(callbackCount == 2)
}

@Test func batchCategorizationProcessesAllNotes() async {
    let categorizer = LocalCategorizer()
    let notes = (0..<5).map { i in
        ParsedNote(title: "Note \(i)", body: "Call the dentist \(i)", sourceFilename: "note\(i).md", originalCreatedAt: nil)
    }

    var totalNotes = 0
    await categorizer.categorize(notes: notes) { batchResult, _ in
        totalNotes += batchResult.notes.count
    }

    #expect(totalNotes == 5)
}
