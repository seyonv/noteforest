import Foundation
import Testing
import SwiftData

@Test func extractActionVerbs() {
    let extractor = TodoExtractor()
    let note = NoteEntry(sourceFilename: "test.md", title: "Errands", body: "Buy milk\nCall dentist\nPick up dry cleaning")
    let todos = extractor.extractTodos(from: [note])

    #expect(todos.count == 3)
    #expect(todos[0].text == "Buy milk")  // Full text preserved (action verb not stripped)
    #expect(todos[1].text.contains("dentist"))
    #expect(todos[2].text.contains("dry cleaning"))
}

@Test func extractNeedToPattern() {
    let extractor = TodoExtractor()
    let note = NoteEntry(sourceFilename: "test.md", title: "Notes", body: "I need to finish the report\nThe weather is nice today")
    let todos = extractor.extractTodos(from: [note])

    #expect(todos.count == 1)
    #expect(todos[0].text.contains("finish the report"))
}

@Test func extractCheckboxes() {
    let extractor = TodoExtractor()
    let note = NoteEntry(sourceFilename: "test.md", title: "Tasks", body: "- [ ] Submit application\n- [x] Review code")
    let todos = extractor.extractTodos(from: [note])

    #expect(todos.count == 2)
}

@Test func skipNonActionLines() {
    let extractor = TodoExtractor()
    let note = NoteEntry(sourceFilename: "test.md", title: "Journal", body: "Today was a good day\nI enjoyed the sunset\nThe coffee was delicious")
    let todos = extractor.extractTodos(from: [note])

    #expect(todos.isEmpty)
}

@Test func deduplicateTodosAcrossNotes() {
    let extractor = TodoExtractor()
    let note1 = NoteEntry(sourceFilename: "a.md", title: "List 1", body: "Buy groceries")
    let note2 = NoteEntry(sourceFilename: "b.md", title: "List 2", body: "Buy groceries")
    let todos = extractor.extractTodos(from: [note1, note2])

    #expect(todos.count == 1)
}

@Test func todosHavePendingStatus() {
    let extractor = TodoExtractor()
    let note = NoteEntry(sourceFilename: "test.md", title: "Tasks", body: "Call the doctor")
    let todos = extractor.extractTodos(from: [note])

    #expect(todos.allSatisfy { $0.status == .pending })
}

@Test func todosTrackSourceNote() {
    let extractor = TodoExtractor()
    let note = NoteEntry(sourceFilename: "test.md", title: "My Tasks", body: "Schedule meeting")
    let todos = extractor.extractTodos(from: [note])

    #expect(todos.first?.sourceNoteTitle == "My Tasks")
    #expect(todos.first?.sourceNoteID == note.id)
}

@Test func emptyNotesProduceNoTodos() {
    let extractor = TodoExtractor()
    let note = NoteEntry(sourceFilename: "test.md", title: "Empty", body: "")
    let todos = extractor.extractTodos(from: [note])

    #expect(todos.isEmpty)
}

@Test func bulletPointsWithActionVerbs() {
    let extractor = TodoExtractor()
    let note = NoteEntry(sourceFilename: "test.md", title: "List", body: "- Buy eggs\n- Fix the leak\n- The sky is blue")
    let todos = extractor.extractTodos(from: [note])

    #expect(todos.count == 2) // "The sky is blue" is not a todo
}
