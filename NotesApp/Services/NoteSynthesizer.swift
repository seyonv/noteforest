import Foundation

// NOTE SYNTHESIZER:
//
//   Takes all notes in a category and produces a clean,
//   organized summary. Merges related info, removes duplicates,
//   adds structure with headers and bullet points.
//
//   [NoteEntry] in category
//       │
//       ▼
//   Extract content → Group by topic → Deduplicate
//       │
//       ▼
//   Format as clean Markdown with headers + bullets
//       │
//       ▼
//   SynthesizedView (title, sections, formatted text)

struct SynthesizedSection: Identifiable {
    let id = UUID()
    let heading: String
    let bullets: [String]
}

struct SynthesizedView {
    let categoryName: String
    let summary: String
    let sections: [SynthesizedSection]
    let noteCount: Int
    let formattedMarkdown: String
}

struct NoteSynthesizer {

    func synthesize(categoryName: String, notes: [NoteEntryData]) -> SynthesizedView {
        guard !notes.isEmpty else {
            return SynthesizedView(
                categoryName: categoryName,
                summary: "No notes in this category.",
                sections: [],
                noteCount: 0,
                formattedMarkdown: ""
            )
        }

        // Extract all content lines from all notes
        let allLines = notes.flatMap { note in
            note.body
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
        }

        // Deduplicate (case-insensitive)
        let uniqueLines = deduplicateLines(allLines)

        // Group lines into logical sections
        let sections = groupIntoSections(uniqueLines, categoryName: categoryName)

        // Build formatted markdown
        let markdown = buildMarkdown(categoryName: categoryName, sections: sections, noteCount: notes.count)

        // Build summary line
        let summary = buildSummary(noteCount: notes.count, sectionCount: sections.count)

        return SynthesizedView(
            categoryName: categoryName,
            summary: summary,
            sections: sections,
            noteCount: notes.count,
            formattedMarkdown: markdown
        )
    }

    // MARK: - Deduplication

    private func deduplicateLines(_ lines: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for line in lines {
            let normalized = line.lowercased()
                .trimmingCharacters(in: .punctuationCharacters)
                .trimmingCharacters(in: .whitespaces)
            if !seen.contains(normalized) && !normalized.isEmpty {
                seen.insert(normalized)
                result.append(line)
            }
        }
        return result
    }

    // MARK: - Grouping

    private func groupIntoSections(_ lines: [String], categoryName: String) -> [SynthesizedSection] {
        // If there are existing markdown headers, use them as section boundaries
        var sections: [SynthesizedSection] = []
        var currentHeading = categoryName
        var currentBullets: [String] = []

        for line in lines {
            if line.hasPrefix("# ") || line.hasPrefix("## ") || line.hasPrefix("### ") {
                // Save previous section
                if !currentBullets.isEmpty {
                    sections.append(SynthesizedSection(heading: currentHeading, bullets: currentBullets))
                    currentBullets = []
                }
                currentHeading = line
                    .replacingOccurrences(of: "### ", with: "")
                    .replacingOccurrences(of: "## ", with: "")
                    .replacingOccurrences(of: "# ", with: "")
            } else {
                // Clean up the line as a bullet point
                var bullet = line
                // Remove existing bullet markers for consistency
                if bullet.hasPrefix("- ") { bullet = String(bullet.dropFirst(2)) }
                if bullet.hasPrefix("* ") { bullet = String(bullet.dropFirst(2)) }
                if bullet.hasPrefix("• ") { bullet = String(bullet.dropFirst(2)) }
                // Remove numbered list markers
                if let range = bullet.range(of: #"^\d+[\.\)]\s*"#, options: .regularExpression) {
                    bullet = String(bullet[range.upperBound...])
                }
                if !bullet.isEmpty {
                    currentBullets.append(bullet)
                }
            }
        }

        // Don't forget the last section
        if !currentBullets.isEmpty {
            sections.append(SynthesizedSection(heading: currentHeading, bullets: currentBullets))
        }

        // If we ended up with just one section with the category name, try to split by content type
        if sections.count == 1 && sections[0].bullets.count > 8 {
            return splitLargeSection(sections[0])
        }

        return sections
    }

    private func splitLargeSection(_ section: SynthesizedSection) -> [SynthesizedSection] {
        // Simple heuristic: split into groups of ~5 bullets
        // with auto-generated sub-headings
        let chunkSize = 5
        var result: [SynthesizedSection] = []
        let chunks = stride(from: 0, to: section.bullets.count, by: chunkSize).map { start in
            Array(section.bullets[start..<min(start + chunkSize, section.bullets.count)])
        }

        for (i, chunk) in chunks.enumerated() {
            let heading = i == 0 ? section.heading : "\(section.heading) (continued)"
            result.append(SynthesizedSection(heading: heading, bullets: chunk))
        }
        return result
    }

    // MARK: - Markdown formatting

    private func buildMarkdown(categoryName: String, sections: [SynthesizedSection], noteCount: Int) -> String {
        var lines: [String] = []

        lines.append("# \(categoryName)")
        lines.append("")
        lines.append("*Synthesized from \(noteCount) note\(noteCount == 1 ? "" : "s")*")
        lines.append("")

        for section in sections {
            if section.heading != categoryName {
                lines.append("## \(section.heading)")
                lines.append("")
            }

            for bullet in section.bullets {
                lines.append("• \(bullet)")
            }
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }

    private func buildSummary(noteCount: Int, sectionCount: Int) -> String {
        "Synthesized from \(noteCount) note\(noteCount == 1 ? "" : "s") into \(sectionCount) section\(sectionCount == 1 ? "" : "s")"
    }
}

// Lightweight data struct to avoid passing SwiftData models to the synthesizer
struct NoteEntryData {
    let title: String
    let body: String
}
