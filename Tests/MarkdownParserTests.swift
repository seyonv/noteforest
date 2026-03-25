import Foundation
import Testing

private func tempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
}

@Test func parseFileWithHeading() throws {
    let dir = try tempDir()
    let fileURL = dir.appendingPathComponent("poker.md")
    try "# Poker Night Notes\n\nHad a great session at the club.".write(to: fileURL, atomically: true, encoding: .utf8)

    let parser = MarkdownParser()
    let note = try parser.parseFile(at: fileURL)
    #expect(note != nil)
    #expect(note?.title == "Poker Night Notes")
    #expect(note?.body.contains("great session") == true)
}

@Test func parseFileWithoutHeading() throws {
    let dir = try tempDir()
    let fileURL = dir.appendingPathComponent("my-errands.md")
    try "Pick up dry cleaning\nCall dentist".write(to: fileURL, atomically: true, encoding: .utf8)

    let parser = MarkdownParser()
    let note = try parser.parseFile(at: fileURL)
    #expect(note != nil)
    #expect(note?.title == "my errands")
    #expect(note?.body.contains("dry cleaning") == true)
}

@Test func skipEmptyFile() throws {
    let dir = try tempDir()
    let fileURL = dir.appendingPathComponent("empty.md")
    try "".write(to: fileURL, atomically: true, encoding: .utf8)

    let parser = MarkdownParser()
    let note = try parser.parseFile(at: fileURL)
    #expect(note == nil)
}

@Test func skipImageOnlyFile() throws {
    let dir = try tempDir()
    let fileURL = dir.appendingPathComponent("images.md")
    try "![](FallbackImage.png)\n![photo](IMG_1234.HEIC)".write(to: fileURL, atomically: true, encoding: .utf8)

    let parser = MarkdownParser()
    let note = try parser.parseFile(at: fileURL)
    #expect(note == nil)
}

@Test func parseDirectory() throws {
    let dir = try tempDir()
    try "# Note One\n\nContent one.".write(to: dir.appendingPathComponent("note1.md"), atomically: true, encoding: .utf8)
    try "# Note Two\n\nContent two.".write(to: dir.appendingPathComponent("note2.md"), atomically: true, encoding: .utf8)
    try "![](FallbackImage.png)".write(to: dir.appendingPathComponent("image_only.md"), atomically: true, encoding: .utf8)

    let parser = MarkdownParser()
    let notes = try parser.parseDirectory(at: dir)
    #expect(notes.count == 2)
}

@Test func parseDirectoryWithSubdirectories() throws {
    let dir = try tempDir()
    let subDir = dir.appendingPathComponent("subfolder")
    try FileManager.default.createDirectory(at: subDir, withIntermediateDirectories: true)
    try "# Root Note\n\nIn root.".write(to: dir.appendingPathComponent("root.md"), atomically: true, encoding: .utf8)
    try "# Sub Note\n\nIn subfolder.".write(to: subDir.appendingPathComponent("sub.md"), atomically: true, encoding: .utf8)

    let parser = MarkdownParser()
    let notes = try parser.parseDirectory(at: dir)
    #expect(notes.count == 2)
}
