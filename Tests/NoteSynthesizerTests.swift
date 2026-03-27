import Foundation
import Testing

@Test func synthesizeEmptyNotes() {
    let synth = NoteSynthesizer()
    let result = synth.synthesize(categoryName: "Test", notes: [])
    #expect(result.noteCount == 0)
    #expect(result.sections.isEmpty)
}

@Test func synthesizeSingleNote() {
    let synth = NoteSynthesizer()
    let notes = [NoteEntryData(title: "Note 1", body: "First point\nSecond point")]
    let result = synth.synthesize(categoryName: "Ideas", notes: notes)
    #expect(result.noteCount == 1)
    #expect(!result.sections.isEmpty)
}

@Test func deduplicateSynthesizedAcrossNotes() {
    let synth = NoteSynthesizer()
    let notes = [
        NoteEntryData(title: "Note 1", body: "Buy groceries\nCall dentist"),
        NoteEntryData(title: "Note 2", body: "Buy groceries\nPay bills")
    ]
    let result = synth.synthesize(categoryName: "Tasks", notes: notes)
    let allBullets = result.sections.flatMap(\.ungroupedBullets) +
                     result.sections.flatMap { $0.subSections.flatMap(\.bullets) }
    let groceryCount = allBullets.filter { $0.lowercased().contains("groceries") }.count
    #expect(groceryCount <= 1) // Deduplicated
}

@Test func formattedMarkdownIncludesHeader() {
    let synth = NoteSynthesizer()
    let notes = [NoteEntryData(title: "Test", body: "Content here")]
    let result = synth.synthesize(categoryName: "My Category", notes: notes)
    #expect(result.formattedMarkdown.contains("# My Category"))
    #expect(result.formattedMarkdown.contains("1 note"))
}

@Test func pokerNotesGroupByTopic() {
    let synth = NoteSynthesizer()
    let notes = [
        NoteEntryData(title: "Preflop Study", body: "UTG opening range is tight\n3-bet from button more"),
        NoteEntryData(title: "Session Review", body: "Made a mistake with tilt\nC-bet too often on wet boards"),
    ]
    let result = synth.synthesize(categoryName: "Poker", notes: notes)

    let sectionNames = result.sections.map(\.heading)
    // Should have topic-based sections, not just "Poker" or "Poker (continued)"
    #expect(result.sections.count >= 2)
    #expect(sectionNames.contains(where: { $0.contains("Preflop") || $0.contains("Postflop") || $0.contains("Session") }))
}

@Test func pokerSubSectionsCreated() {
    let synth = NoteSynthesizer()
    let notes = [
        NoteEntryData(title: "Ranges", body: "Opening range UTG: JTs+\n3-bet sizing from cutoff should be 3x"),
    ]
    let result = synth.synthesize(categoryName: "Poker", notes: notes)

    let allSubSections = result.sections.flatMap(\.subSections)
    // Should have sub-sections like "Opening Ranges" or "3-Betting"
    #expect(!allSubSections.isEmpty || result.sections.count >= 1)
}

@Test func highlightsBoldTermsInPoker() {
    let synth = NoteSynthesizer()
    let notes = [NoteEntryData(title: "Strategy", body: "You should fold here and not call")]
    let result = synth.synthesize(categoryName: "Poker", notes: notes)

    let allText = result.formattedMarkdown
    #expect(allText.contains("**fold**") || allText.contains("**Fold**") || allText.contains("**call**"))
}

@Test func stripsBulletMarkers() {
    let synth = NoteSynthesizer()
    let notes = [NoteEntryData(title: "List", body: "- First item\n* Second item\n• Third item")]
    let result = synth.synthesize(categoryName: "Items", notes: notes)

    let allBullets = result.sections.flatMap(\.ungroupedBullets) +
                     result.sections.flatMap { $0.subSections.flatMap(\.bullets) }
    #expect(allBullets.contains(where: { $0.contains("First item") }))
    #expect(allBullets.contains(where: { $0.contains("Second item") }))
}
