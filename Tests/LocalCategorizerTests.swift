import Foundation
import Testing

@Test func categorizeErrand() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Errands", body: "Pick up dry cleaning", sourceFilename: "errands.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path.first == "Personal")
    #expect(path.last == "Shopping & Errands")
}

@Test func categorizePokerHand() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Poker Session", body: "Played the tournament, went all-in preflop", sourceFilename: "poker.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path.first == "Poker")
}

@Test func categorizePokerStrategy() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "GTO vs Exploitative", body: "Solver shows equilibrium play at this node", sourceFilename: "gto.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path == ["Poker", "Strategy & Theory"])
}

@Test func categorizePokerPreflop() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Preflop 3-bet sizing", body: "3-bet from the button should be 3x", sourceFilename: "preflop.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path == ["Poker", "Preflop"])
}

@Test func categorizeCodeSnippet() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Ruby script", body: "def process_data(input)\n  return input.map { |x| x * 2 }\nend", sourceFilename: "code.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path.first == "Technical")
}

@Test func categorizeContactInfo() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "John Smith", body: "john@example.com\n555-123-4567", sourceFilename: "contact.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path == ["People & Contacts", "Contact Info"])
}

@Test func categorizeBook() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Reading List", body: "Must read books for this quarter", sourceFilename: "books.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path.first == "Learning & Reference")
    #expect(path.last == "Books & Resources")
}

@Test func fragmentGoesToQuickCaptures() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "0324", body: "", sourceFilename: "0324.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path == ["Quick Captures"])
}

@Test func categorizeSalesNote() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Cold Email Strategy", body: "Outreach to prospects via cold email pipeline", sourceFilename: "sales.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path == ["Work & Projects", "Sales & Outreach"])
}

@Test func categorizeConferenceNote() {
    let categorizer = LocalCategorizer()
    let note = ParsedNote(title: "Quantcon Notes", body: "Key takeaways from the conference keynote", sourceFilename: "conf.md", originalCreatedAt: nil)
    let path = categorizer.categorizeOne(note)
    #expect(path == ["Meetings & Events", "Conference Notes"])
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

    #expect(callbackCount == 2) // 25 / 20 = 2 batches
}

@Test func batchCategorizationProcessesAllNotes() async {
    let categorizer = LocalCategorizer()
    let notes = (0..<5).map { i in
        ParsedNote(title: "Task \(i)", body: "Need to finish task \(i)", sourceFilename: "note\(i).md", originalCreatedAt: nil)
    }

    var totalNotes = 0
    await categorizer.categorize(notes: notes) { batchResult, _ in
        totalNotes += batchResult.notes.count
    }

    #expect(totalNotes == 5)
}
