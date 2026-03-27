import Foundation

// LOCAL CATEGORIZER:
//
// Priority-based heuristic categorization tuned for real Apple Notes patterns.
// Detection order: contacts → code → fragments → title keywords → body keywords.
// Preserves the streaming batch API for animated UI updates.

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

            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    /// Categorize a single note (public, for adding new notes)
    func categorizeOne(_ note: ParsedNote) -> [String] {
        categorize(note)
    }

    // MARK: - Main categorization logic (priority-ordered detection)

    private func categorize(_ note: ParsedNote) -> [String] {
        let title = note.title.lowercased()
        let body = note.body.lowercased()
        let full = title + " " + body
        let wordCount = full.split(separator: " ").count

        // Priority 1: Contact detection
        if isContactNote(title: title, body: body) {
            return ["People & Contacts", "Contact Info"]
        }

        // Priority 2: Code detection
        if isCodeNote(body: body) {
            return detectCodeSubcategory(title: title, body: body)
        }

        // Priority 3: Fragment detection (very short, no clear keywords)
        if wordCount < 10 && !hasAnyKeyword(full) {
            return ["Quick Captures"]
        }

        // Priority 4: Title-based keyword matching
        if let path = matchKeywords(title) {
            return path
        }

        // Priority 5: Body-based keyword matching
        if let path = matchKeywords(full) {
            return path
        }

        // Priority 6: People notes (looser match, after keywords)
        if isPeopleNote(title: title, body: body) {
            return ["People & Contacts", "Notes on People"]
        }

        return ["Quick Captures"]
    }

    // MARK: - Contact detection

    private static let emailPattern = try! NSRegularExpression(
        pattern: #"[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}"#
    )
    private static let phonePattern = try! NSRegularExpression(
        pattern: #"(?:\+?1[-.\s]?)?\(?\d{3}\)?[-.\s]?\d{3}[-.\s]?\d{4}"#
    )

    private func isContactNote(title: String, body: String) -> Bool {
        let full = title + " " + body
        let range = NSRange(full.startIndex..., in: full)
        let hasEmail = Self.emailPattern.firstMatch(in: full, range: range) != nil
        let hasPhone = Self.phonePattern.firstMatch(in: full, range: range) != nil

        if !hasEmail && !hasPhone { return false }

        // If it's short and has contact info, it's a contact note
        let lineCount = body.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
        if lineCount <= 5 { return true }

        // "Name, Title at Company" pattern in title
        let titleHasNamePattern = title.contains(",") && (title.contains(" at ") || title.contains(" @ "))
        if titleHasNamePattern { return true }

        return false
    }

    // MARK: - Code detection

    private static let codeKeywords = [
        "def ", "func ", "function ", "class ", "import ", "require(",
        "require '", "require \"", "console.", "puts ", "print(",
        "println(", "return ", "const ", "let ", "var ", "if (", "else {",
        "end\n", "end ", "=> ", "-> ", "module ", "include ",
        "#!/", "gem ", "bundle ", "npm ", "pip ", "brew ",
    ]

    private static let codePatterns = try! NSRegularExpression(
        pattern: #"(?:^\s{2,}[\w\.\(\)]+|`[^`]+`|\{[^}]+\}|\[[^\]]+\])"#,
        options: .anchorsMatchLines
    )

    private func isCodeNote(body: String) -> Bool {
        let codeKeywordCount = Self.codeKeywords.filter { body.contains($0) }.count
        if codeKeywordCount >= 2 { return true }

        // Check for indented code blocks (3+ indented lines)
        let lines = body.components(separatedBy: "\n")
        let indentedLines = lines.filter { $0.hasPrefix("  ") || $0.hasPrefix("\t") }
        if indentedLines.count >= 3 { return true }

        // Backtick code blocks
        if body.contains("```") { return true }

        return false
    }

    private func detectCodeSubcategory(title: String, body: String) -> [String] {
        let full = title + " " + body
        let sysDesignKeywords = ["architecture", "database", "schema", "api ", "server", "deploy",
                                  "infrastructure", "microservice", "endpoint", "rest ", "graphql",
                                  "docker", "kubernetes", "aws", "redis", "postgres", "mongo"]
        if sysDesignKeywords.contains(where: { full.contains($0) }) {
            return ["Technical", "System Design"]
        }

        let toolsKeywords = ["bash", "terminal", "shortcut", "install", "config", "setup",
                              "sublime", "vim", "git ", "zsh", "brew ", ".bashrc", ".zshrc",
                              "alias ", "chmod", "ssh ", "dotfile"]
        if toolsKeywords.contains(where: { full.contains($0) }) {
            return ["Technical", "Tools & Setup"]
        }

        return ["Technical", "Code & Snippets"]
    }

    // MARK: - People note detection (loose)

    private func isPeopleNote(title: String, body: String) -> Bool {
        let peoplePatterns = ["meeting with ", "notes on ", " said ", "spoke with ",
                               "call with ", "chat with ", "intro to ", "met "]
        if peoplePatterns.contains(where: { title.contains($0) || body.contains($0) }) {
            return true
        }
        // "Name, Title at Company" in title
        if title.contains(",") && (title.contains(" at ") || title.contains(" @ ")) {
            return true
        }
        return false
    }

    // MARK: - Keyword matching

    private func matchKeywords(_ text: String) -> [String]? {
        for rule in Self.keywordRules {
            if rule.keywords.contains(where: { text.contains($0) }) {
                return rule.path
            }
        }
        return nil
    }

    private func hasAnyKeyword(_ text: String) -> Bool {
        Self.keywordRules.contains { rule in
            rule.keywords.contains(where: { text.contains($0) })
        }
    }

    // MARK: - Keyword rules (ordered by specificity, first match wins)

    private struct KeywordRule {
        let path: [String]
        let keywords: [String]
    }

    private static let keywordRules: [KeywordRule] = [
        // -- Poker (top-level, with sub-categories) --
        KeywordRule(path: ["Poker", "Strategy & Theory"], keywords: [
            "gto", "solver", "equilibrium", "range", "equity",
            "pot odds", "implied odds", "ev ", "expected value",
            "mdf", "polariz", "merged range", "node lock",
            "exploitat", "frequency",
        ]),
        KeywordRule(path: ["Poker", "Preflop"], keywords: [
            "preflop", "pre-flop", "opening range", "open raise",
            "3-bet", "3bet", "4-bet", "4bet", "squeeze", "cold call",
            "utg", "hijack", "cutoff", "button", "small blind", "big blind",
            "limp", "open fold",
        ]),
        KeywordRule(path: ["Poker", "Postflop"], keywords: [
            "flop", "turn", "river", "c-bet", "cbet", "continuation bet",
            "bet size", "overbet", "check-raise", "check raise",
            "barrel", "probe", "donk", "board texture",
            "dry board", "wet board",
        ]),
        KeywordRule(path: ["Poker", "Player Reads"], keywords: [
            "fish", "station", "maniac", "nit", "recreational",
            "villain", "tell", "tendency", "opponent", "player type",
            "read ", "exploit", "adjust",
        ]),
        KeywordRule(path: ["Poker", "Session Notes"], keywords: [
            "session", "buy-in", "buy in", "bankroll", "tilt",
            "mistake", "leak", "discipline", "table select",
            "cash game", "deep stack",
        ]),
        KeywordRule(path: ["Poker", "Hand Analysis"], keywords: [
            "hand history", "hand analysis", "holdem",
            "all-in", "all in", "pot ", "showdown",
        ]),
        // Catch-all poker
        KeywordRule(path: ["Poker"], keywords: [
            "poker", "no limit", "tournament", "bluff", "fold",
            "raise ", "bet ", "blinds",
        ]),

        // -- Finance & Legal --
        KeywordRule(path: ["Finance & Legal"], keywords: [
            "budget", "expense", "invoice", "tax ", "taxes",
            "legal", "contract", "regulatory", "compliance",
            "revenue", "profit", "loss", "financial", "accounting",
            "payroll", "billing", "receipt",
        ]),

        // -- Conference Notes (before generic meetings) --
        KeywordRule(path: ["Meetings & Events", "Conference Notes"], keywords: [
            "conference", "quantcon", "summit", "keynote", "speaker",
            "expo", "hackathon", "workshop", "seminar", "symposium",
            "booth", "sponsor",
        ]),

        // -- Call & Meeting Notes --
        KeywordRule(path: ["Meetings & Events", "Call & Meeting Notes"], keywords: [
            "meeting note", "call note", "meeting with", "call with",
            "agenda", "minutes", "sync ", "standup", "stand-up",
            "discussion", "action items", "follow up", "debrief",
            "1:1", "one on one", "retro",
        ]),

        // -- Sales & Outreach --
        KeywordRule(path: ["Work & Projects", "Sales & Outreach"], keywords: [
            "sales", "prospect", "lead ", "leads", "outreach",
            "cold email", "pitch", "demo ", "pipeline", "crm",
            "close ", "deal", "quota", "commission", "objection",
            "follow-up email",
        ]),

        // -- Templates & Scripts --
        KeywordRule(path: ["Work & Projects", "Templates & Scripts"], keywords: [
            "template", "email draft", "draft email", "script for",
            "copy for", "subject line", "email copy", "swipe file",
            "canned response",
        ]),

        // -- Strategy & Planning --
        KeywordRule(path: ["Work & Projects", "Strategy & Planning"], keywords: [
            "strategy", "roadmap", "goals", "okr", "timeline",
            "milestone", "quarterly plan", "annual plan", "initiative",
            "north star", "kpi", "objective",
        ]),

        // -- Tasks & Checklists --
        KeywordRule(path: ["Work & Projects", "Tasks & Checklists"], keywords: [
            "task", "todo", "to-do", "to do", "checklist", "sprint",
            "deliverable", "deadline", "due date", "action item",
            "priority", "backlog", "jira", "ticket", "assigned",
            "need to", "don't forget", "reminder",
        ]),

        // -- System Design (catch non-code system design) --
        KeywordRule(path: ["Technical", "System Design"], keywords: [
            "architecture", "database", "schema", "api design",
            "infrastructure", "microservice", "deploy", "devops",
            "docker", "kubernetes", "aws ", "ci/cd", "load balancer",
        ]),

        // -- Tools & Setup --
        KeywordRule(path: ["Technical", "Tools & Setup"], keywords: [
            "bash ", "terminal", "shortcut", "install ", "config",
            "setup", "sublime", "vim ", "git ", "zsh", "dotfile",
            "cli ", "command line",
        ]),

        // -- Product Ideas --
        KeywordRule(path: ["Ideas & Insights", "Product Ideas"], keywords: [
            "idea", "feature idea", "build ", "product idea",
            "app idea", "startup", "mvp", "prototype", "side project",
            "what if we", "we should build",
        ]),

        // -- Business Ideas --
        KeywordRule(path: ["Ideas & Insights", "Business Ideas"], keywords: [
            "market", "monetize", "pricing", "competitor",
            "business model", "growth", "acquisition", "retention",
            "funnel", "conversion", "unit economics",
        ]),

        // -- Tutorials & Guides --
        KeywordRule(path: ["Learning & Reference", "Tutorials & Guides"], keywords: [
            "tutorial", "guide", "how to", "step by step", "learn ",
            "course", "lesson", "walkthrough", "cheat sheet",
        ]),

        // -- Books & Resources --
        KeywordRule(path: ["Learning & Reference", "Books & Resources"], keywords: [
            "book ", "books", "reading list", "article", "podcast",
            "video", "resource", "recommend", "must read", "tldr",
        ]),

        // -- Travel --
        KeywordRule(path: ["Personal", "Travel"], keywords: [
            "flight", "hotel", "trip", "travel", "airport",
            "restaurant", "itinerary", "airbnb", "booking",
            "vacation", "passport", "packing",
        ]),

        // -- Health & Wellness --
        KeywordRule(path: ["Personal", "Health & Wellness"], keywords: [
            "doctor", "health", "gym", "workout", "exercise",
            "diet", "medical", "appointment", "prescription",
            "therapy", "mental health", "yoga", "meditation",
            "weight", "calories",
        ]),

        // -- Shopping & Errands --
        KeywordRule(path: ["Personal", "Shopping & Errands"], keywords: [
            "buy ", "pick up", "grocery", "store", "order",
            "return ", "errand", "shopping", "amazon", "shipped",
            "delivery", "cart",
        ]),

        // -- Broad work catch-all (last resort before Quick Captures) --
        KeywordRule(path: ["Work & Projects"], keywords: [
            "work", "project", "client", "presentation",
            "email", "office", "quarterly", "review", "feedback",
        ]),
    ]
}
