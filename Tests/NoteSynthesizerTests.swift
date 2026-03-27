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
    #expect(result.sections[0].bullets.count == 2)
}

@Test func deduplicateSynthesizedAcrossNotes() {
    let synth = NoteSynthesizer()
    let notes = [
        NoteEntryData(title: "Note 1", body: "Buy groceries\nCall dentist"),
        NoteEntryData(title: "Note 2", body: "Buy groceries\nPay bills")
    ]
    let result = synth.synthesize(categoryName: "Tasks", notes: notes)

    let allBullets = result.sections.flatMap(\.bullets)
    let groceryCount = allBullets.filter { $0.lowercased().contains("groceries") }.count
    #expect(groceryCount == 1) // Deduplicated
}

@Test func preserveMarkdownHeaders() {
    let synth = NoteSynthesizer()
    let notes = [NoteEntryData(title: "Guide", body: "## Setup\nInstall Xcode\n## Usage\nOpen the app")]
    let result = synth.synthesize(categoryName: "Docs", notes: notes)

    let headings = result.sections.map(\.heading)
    #expect(headings.contains("Setup"))
    #expect(headings.contains("Usage"))
}

@Test func formattedMarkdownIncludesHeader() {
    let synth = NoteSynthesizer()
    let notes = [NoteEntryData(title: "Test", body: "Content here")]
    let result = synth.synthesize(categoryName: "My Category", notes: notes)

    #expect(result.formattedMarkdown.contains("# My Category"))
    #expect(result.formattedMarkdown.contains("Synthesized from 1 note"))
}

@Test func largeSectionGetsSplit() {
    let synth = NoteSynthesizer()
    let lines = (0..<15).map { "Item number \($0)" }.joined(separator: "\n")
    let notes = [NoteEntryData(title: "Big", body: lines)]
    let result = synth.synthesize(categoryName: "Large", notes: notes)

    // With 15 unique lines, should split into multiple sections
    #expect(result.sections.count > 1)
}

@Test func stripsBulletMarkers() {
    let synth = NoteSynthesizer()
    let notes = [NoteEntryData(title: "List", body: "- First item\n* Second item\n• Third item")]
    let result = synth.synthesize(categoryName: "Items", notes: notes)

    let bullets = result.sections.flatMap(\.bullets)
    #expect(bullets.contains("First item"))
    #expect(bullets.contains("Second item"))
    #expect(bullets.contains("Third item"))
}
