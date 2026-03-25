import Foundation

struct ParsedNote {
    let title: String
    let body: String
    let sourceFilename: String
    let originalCreatedAt: Date?
}

// PARSING PIPELINE:
//
//   Directory URL
//       │
//       ▼
//   Enumerate .md files
//       │
//       ▼
//   For each file:
//       ├── Read UTF-8 text
//       ├── Extract title (# heading or filename)
//       ├── Extract body (everything after title line)
//       ├── Get creation date from file attributes
//       └── Skip if empty/image-only
//       │
//       ▼
//   [ParsedNote]

struct MarkdownParser {

    /// Parse all .md files in a directory into notes.
    func parseDirectory(at url: URL) throws -> [ParsedNote] {
        let fileManager = FileManager.default
        let contents = try fileManager.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.creationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        let mdFiles = contents.filter { $0.pathExtension.lowercased() == "md" }
        var notes: [ParsedNote] = []

        for fileURL in mdFiles {
            if let note = try? parseFile(at: fileURL) {
                notes.append(note)
            }
        }

        // Also check subdirectories (Exporter app nests by folder)
        let subdirs = contents.filter { url in
            var isDir: ObjCBool = false
            return fileManager.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
        }

        for subdir in subdirs {
            if let subNotes = try? parseDirectory(at: subdir) {
                notes.append(contentsOf: subNotes)
            }
        }

        return notes
    }

    /// Parse a single .md file into a note.
    func parseFile(at url: URL) throws -> ParsedNote? {
        let text = try String(contentsOf: url, encoding: .utf8)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

        // Skip empty files
        guard !trimmed.isEmpty else { return nil }

        // Skip image-only files (just markdown image references)
        if isImageOnly(trimmed) { return nil }

        let (title, body) = extractTitleAndBody(from: trimmed, filename: url.lastPathComponent)

        // Skip notes with no meaningful text content
        guard !title.isEmpty || !body.isEmpty else { return nil }

        let creationDate = try? url.resourceValues(forKeys: [.creationDateKey]).creationDate

        return ParsedNote(
            title: title.isEmpty ? "Untitled" : title,
            body: body,
            sourceFilename: url.lastPathComponent,
            originalCreatedAt: creationDate
        )
    }

    // MARK: - Private

    private func extractTitleAndBody(from text: String, filename: String) -> (title: String, body: String) {
        let lines = text.components(separatedBy: .newlines)

        // Look for a markdown heading as the title
        if let firstLine = lines.first {
            let headingPattern = /^#{1,3}\s+(.+)$/
            if let match = firstLine.firstMatch(of: headingPattern) {
                let title = String(match.1).trimmingCharacters(in: .whitespaces)
                let body = lines.dropFirst()
                    .joined(separator: "\n")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                return (title, body)
            }
        }

        // No heading found — use filename (sans extension) as title, whole text as body
        let filenameTitle = filename
            .replacingOccurrences(of: ".md", with: "")
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")

        return (filenameTitle, text)
    }

    private func isImageOnly(_ text: String) -> Bool {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // If every non-empty line is an image reference, it's image-only
        guard !lines.isEmpty else { return true }
        return lines.allSatisfy { line in
            line.hasPrefix("![") || line.hasPrefix("FallbackImage") || line.hasPrefix("![](")
        }
    }
}
