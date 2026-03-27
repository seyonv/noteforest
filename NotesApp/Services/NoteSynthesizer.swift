import Foundation

// NOTE SYNTHESIZER (v2):
//
// Groups content by TOPIC, not by source note. All bullets about
// "c-betting" from 5 different notes land in one section.
//
//   [NoteEntry] in category
//       │
//       ▼
//   Extract all lines → Clean & deduplicate
//       │
//       ▼
//   Classify each line into a topic cluster (keyword-based)
//       │
//       ▼
//   Group clusters into sections with H2/H3 headers
//       │
//       ▼
//   Bold key terms, format clean markdown
//       │
//       ▼
//   SynthesizedView with structured sections

struct SynthesizedSection: Identifiable {
    let id = UUID()
    let heading: String
    let subSections: [SynthesizedSubSection]
    let ungroupedBullets: [String] // bullets that don't fit a subsection
}

struct SynthesizedSubSection: Identifiable {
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

struct NoteEntryData {
    let title: String
    let body: String
}

struct NoteSynthesizer {

    func synthesize(categoryName: String, notes: [NoteEntryData]) -> SynthesizedView {
        guard !notes.isEmpty else {
            return SynthesizedView(
                categoryName: categoryName, summary: "No notes in this category.",
                sections: [], noteCount: 0, formattedMarkdown: ""
            )
        }

        // Extract and clean all lines from all notes
        let allLines = extractLines(from: notes)
        let uniqueLines = deduplicateLines(allLines)

        // Find topic rules for this category, or use generic rules
        let rules = topicRules(for: categoryName)

        // Classify lines into topic buckets
        var buckets: [String: [String]] = [:]
        var uncategorized: [String] = []

        for line in uniqueLines {
            if let topic = classifyLine(line, rules: rules) {
                buckets[topic, default: []].append(highlightTerms(line, category: categoryName))
            } else {
                uncategorized.append(highlightTerms(line, category: categoryName))
            }
        }

        // Build sections from buckets (ordered by rule order)
        let sections = buildSections(buckets: buckets, uncategorized: uncategorized, rules: rules, categoryName: categoryName)
        let markdown = buildMarkdown(categoryName: categoryName, sections: sections, noteCount: notes.count)
        let summary = "\(notes.count) note\(notes.count == 1 ? "" : "s") organized into \(sections.count) section\(sections.count == 1 ? "" : "s")"

        return SynthesizedView(
            categoryName: categoryName, summary: summary,
            sections: sections, noteCount: notes.count, formattedMarkdown: markdown
        )
    }

    // MARK: - Line extraction

    private func extractLines(from notes: [NoteEntryData]) -> [String] {
        notes.flatMap { note in
            // Include the note title as context
            var lines = [note.title]
            lines += note.body
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            return lines
        }
    }

    private func deduplicateLines(_ lines: [String]) -> [String] {
        var seen = Set<String>()
        return lines.compactMap { line in
            let cleaned = cleanBullet(line)
            let normalized = cleaned.lowercased().trimmingCharacters(in: .punctuationCharacters)
            guard !normalized.isEmpty, !seen.contains(normalized) else { return nil }
            seen.insert(normalized)
            return cleaned
        }
    }

    private func cleanBullet(_ line: String) -> String {
        var text = line
        for prefix in ["- [ ] ", "- [x] ", "- ", "* ", "• ", "· "] {
            if text.hasPrefix(prefix) { text = String(text.dropFirst(prefix.count)); break }
        }
        if let range = text.range(of: #"^\d+[\.\)]\s*"#, options: .regularExpression) {
            text = String(text[range.upperBound...])
        }
        // Strip markdown headers (they become section boundaries, not bullets)
        if text.hasPrefix("# ") || text.hasPrefix("## ") || text.hasPrefix("### ") {
            text = text.replacingOccurrences(of: "### ", with: "")
                .replacingOccurrences(of: "## ", with: "")
                .replacingOccurrences(of: "# ", with: "")
        }
        return text.trimmingCharacters(in: .whitespaces)
    }

    // MARK: - Topic classification

    private struct TopicRule {
        let section: String
        let subSection: String?
        let keywords: [String]
    }

    private func classifyLine(_ line: String, rules: [TopicRule]) -> String? {
        let lower = line.lowercased()
        for rule in rules {
            if rule.keywords.contains(where: { lower.contains($0) }) {
                if let sub = rule.subSection {
                    return "\(rule.section)|\(sub)"
                }
                return rule.section
            }
        }
        return nil
    }

    // MARK: - Category-specific topic rules

    private func topicRules(for category: String) -> [TopicRule] {
        let lower = category.lowercased()

        if lower.contains("poker") {
            return pokerRules
        } else if lower.contains("technical") || lower.contains("code") {
            return technicalRules
        } else if lower.contains("work") || lower.contains("sales") || lower.contains("task") {
            return workRules
        } else if lower.contains("people") || lower.contains("contact") {
            return peopleRules
        } else if lower.contains("idea") {
            return ideasRules
        } else {
            return genericRules
        }
    }

    private var pokerRules: [TopicRule] {
        [
            TopicRule(section: "Preflop Strategy", subSection: "Opening Ranges", keywords: ["open raise", "opening range", "utg", "hijack", "cutoff", "button", "open fold", "limp"]),
            TopicRule(section: "Preflop Strategy", subSection: "3-Betting & 4-Betting", keywords: ["3-bet", "3bet", "4-bet", "4bet", "squeeze", "cold call"]),
            TopicRule(section: "Postflop Play", subSection: "C-Betting", keywords: ["c-bet", "cbet", "continuation bet", "c bet", "flop bet"]),
            TopicRule(section: "Postflop Play", subSection: "Bet Sizing", keywords: ["bet size", "sizing", "overbet", "1/3", "2/3", "half pot", "pot size"]),
            TopicRule(section: "Postflop Play", subSection: "Board Texture", keywords: ["dry board", "wet board", "paired board", "monotone", "board texture", "connected"]),
            TopicRule(section: "Math & Theory", subSection: nil, keywords: ["equity", "pot odds", "implied odds", "ev ", "expected value", "mdf", "frequency", "outs"]),
            TopicRule(section: "Player Types & Reads", subSection: nil, keywords: ["fish", "station", "maniac", "nit", "regular", "recreational", "opponent", "villain", "tell", "tendency"]),
            TopicRule(section: "Session Notes & Leaks", subSection: nil, keywords: ["session", "mistake", "leak", "tilt", "discipline", "bankroll", "buy-in", "stack"]),
            TopicRule(section: "Solver & GTO", subSection: nil, keywords: ["solver", "gto", "nash", "equilibrium", "node lock", "exploitat"]),
            TopicRule(section: "Cash Game Tips", subSection: nil, keywords: ["cash game", "deep stack", "short stack", "table select", "quit", "leaving"]),
        ]
    }

    private var technicalRules: [TopicRule] {
        [
            TopicRule(section: "Commands & Snippets", subSection: nil, keywords: ["command", "run ", "execute", "terminal", "bash", "brew ", "npm ", "pip "]),
            TopicRule(section: "Architecture & Design", subSection: nil, keywords: ["architecture", "design pattern", "schema", "model", "database", "api "]),
            TopicRule(section: "Debugging & Fixes", subSection: nil, keywords: ["bug", "fix", "error", "issue", "debug", "crash", "stack trace"]),
            TopicRule(section: "Setup & Config", subSection: nil, keywords: ["install", "setup", "config", "environment", "dotfile", "path"]),
            TopicRule(section: "Concepts & Learning", subSection: nil, keywords: ["concept", "pattern", "principle", "best practice", "tip", "trick"]),
        ]
    }

    private var workRules: [TopicRule] {
        [
            TopicRule(section: "Active Tasks", subSection: nil, keywords: ["task", "todo", "to-do", "need to", "action item", "deadline"]),
            TopicRule(section: "Strategy & Goals", subSection: nil, keywords: ["strategy", "goal", "objective", "okr", "milestone", "roadmap"]),
            TopicRule(section: "Communication", subSection: nil, keywords: ["email", "template", "script", "pitch", "outreach", "follow up"]),
            TopicRule(section: "Notes & Observations", subSection: nil, keywords: ["note", "observation", "learned", "insight", "takeaway"]),
        ]
    }

    private var peopleRules: [TopicRule] {
        [
            TopicRule(section: "Contact Details", subSection: nil, keywords: ["@", "email", "phone", ".com", "linkedin"]),
            TopicRule(section: "Conversation Notes", subSection: nil, keywords: ["said", "mentioned", "discussed", "told me", "meeting with"]),
            TopicRule(section: "Background & Context", subSection: nil, keywords: ["works at", "role", "founded", "investor", "partner", "ceo", "cto"]),
        ]
    }

    private var ideasRules: [TopicRule] {
        [
            TopicRule(section: "Product Ideas", subSection: nil, keywords: ["build", "feature", "app", "product", "mvp", "prototype"]),
            TopicRule(section: "Growth & Marketing", subSection: nil, keywords: ["growth", "market", "user", "acquisition", "funnel", "conversion"]),
            TopicRule(section: "Business Model", subSection: nil, keywords: ["revenue", "pricing", "monetize", "subscription", "freemium"]),
        ]
    }

    private var genericRules: [TopicRule] {
        [
            TopicRule(section: "Key Points", subSection: nil, keywords: ["important", "key", "main", "critical", "essential", "must"]),
            TopicRule(section: "Action Items", subSection: nil, keywords: ["need to", "should", "todo", "task", "do ", "action"]),
            TopicRule(section: "Reference", subSection: nil, keywords: ["link", "url", "resource", "source", "see ", "refer"]),
        ]
    }

    // MARK: - Highlight important terms

    private func highlightTerms(_ line: String, category: String) -> String {
        var result = line

        // Bold key terms based on category
        let termsToHighlight = highlightableTerms(for: category)
        for term in termsToHighlight {
            // Case-insensitive replace with bold markdown
            if let range = result.range(of: term, options: .caseInsensitive) {
                let matched = String(result[range])
                result = result.replacingCharacters(in: range, with: "**\(matched)**")
            }
        }

        return result
    }

    private func highlightableTerms(for category: String) -> [String] {
        let lower = category.lowercased()
        if lower.contains("poker") {
            return ["fold", "raise", "call", "all-in", "c-bet", "3-bet", "bluff",
                    "equity", "pot odds", "EV", "GTO", "exploitative", "solver"]
        } else if lower.contains("technical") {
            return [] // Don't bold code terms — they're already formatted
        }
        return []
    }

    // MARK: - Build sections from classified buckets

    private func buildSections(
        buckets: [String: [String]],
        uncategorized: [String],
        rules: [TopicRule],
        categoryName: String
    ) -> [SynthesizedSection] {
        // Collect unique section names in rule order
        var sectionOrder: [String] = []
        for rule in rules {
            if !sectionOrder.contains(rule.section) {
                sectionOrder.append(rule.section)
            }
        }

        var sections: [SynthesizedSection] = []

        for sectionName in sectionOrder {
            // Find all buckets that belong to this section
            var subSections: [SynthesizedSubSection] = []
            var sectionBullets: [String] = []

            for (key, bullets) in buckets {
                if key == sectionName {
                    sectionBullets.append(contentsOf: bullets)
                } else if key.hasPrefix("\(sectionName)|") {
                    let subName = String(key.dropFirst(sectionName.count + 1))
                    subSections.append(SynthesizedSubSection(heading: subName, bullets: bullets))
                }
            }

            if !sectionBullets.isEmpty || !subSections.isEmpty {
                sections.append(SynthesizedSection(
                    heading: sectionName,
                    subSections: subSections.sorted(by: { $0.heading < $1.heading }),
                    ungroupedBullets: sectionBullets
                ))
            }
        }

        // Add uncategorized as "Other Notes" if they exist
        if !uncategorized.isEmpty {
            sections.append(SynthesizedSection(
                heading: "Other Notes",
                subSections: [],
                ungroupedBullets: uncategorized
            ))
        }

        return sections
    }

    // MARK: - Markdown output

    private func buildMarkdown(categoryName: String, sections: [SynthesizedSection], noteCount: Int) -> String {
        var lines: [String] = []
        lines.append("# \(categoryName)")
        lines.append("*Organized from \(noteCount) note\(noteCount == 1 ? "" : "s")*")
        lines.append("")

        for section in sections {
            lines.append("## \(section.heading)")
            lines.append("")

            for sub in section.subSections {
                lines.append("### \(sub.heading)")
                for bullet in sub.bullets {
                    lines.append("• \(bullet)")
                }
                lines.append("")
            }

            for bullet in section.ungroupedBullets {
                lines.append("• \(bullet)")
            }
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }
}
