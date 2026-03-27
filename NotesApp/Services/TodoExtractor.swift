import Foundation

// TODO EXTRACTOR:
//
//   Scans note content for lines that look like action items.
//   Uses keyword patterns to detect tasks, errands, reminders.
//
//   [NoteEntry] → extract lines matching todo patterns → [PossibleTodo]

struct PossibleTodo: Identifiable, Equatable {
    let id: UUID
    let text: String
    let sourceNoteTitle: String
    let sourceNoteID: UUID
    var status: TodoStatus

    static func == (lhs: PossibleTodo, rhs: PossibleTodo) -> Bool {
        lhs.id == rhs.id && lhs.status == rhs.status
    }
}

enum TodoStatus: String, Equatable {
    case pending    // Not yet acted on
    case done       // Marked as completed
    case dismissed  // User said "not a to-do"
}

struct TodoExtractor {

    func extractTodos(from notes: [NoteEntry]) -> [PossibleTodo] {
        var todos: [PossibleTodo] = []

        for note in notes {
            let lines = note.body.components(separatedBy: .newlines)
            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { continue }

                if looksLikeTodo(trimmed) {
                    let cleaned = cleanTodoText(trimmed)
                    guard !cleaned.isEmpty else { continue }

                    // Deduplicate by text
                    if !todos.contains(where: { $0.text.lowercased() == cleaned.lowercased() }) {
                        todos.append(PossibleTodo(
                            id: UUID(),
                            text: cleaned,
                            sourceNoteTitle: note.title,
                            sourceNoteID: note.id,
                            status: .pending
                        ))
                    }
                }
            }
        }

        return todos
    }

    // MARK: - Detection

    private func looksLikeTodo(_ line: String) -> Bool {
        let lower = line.lowercased()

        // Existing checkbox patterns
        if lower.hasPrefix("- [ ]") || lower.hasPrefix("- [x]") || lower.hasPrefix("☐") || lower.hasPrefix("☑") {
            return true
        }

        // Action verb patterns at start of line
        let actionStarts = [
            "buy ", "pick up ", "call ", "email ", "text ", "send ", "schedule ",
            "book ", "make ", "get ", "return ", "cancel ", "renew ", "pay ",
            "fix ", "clean ", "organize ", "update ", "check ", "follow up ",
            "remind ", "set up ", "look into ", "research ", "figure out ",
            "sign up ", "register ", "apply ", "submit ", "order ", "finish ",
        ]
        if actionStarts.contains(where: { lower.hasPrefix($0) }) { return true }

        // "Need to" / "Have to" / "Should" / "Don't forget" patterns
        let todoPatterns = [
            "need to ", "have to ", "gotta ", "must ", "should ",
            "don't forget ", "dont forget ", "remember to ",
            "todo:", "to-do:", "to do:",
            "action item:", "task:",
        ]
        if todoPatterns.contains(where: { lower.contains($0) }) { return true }

        // Bullet points that start with action verbs
        if (lower.hasPrefix("- ") || lower.hasPrefix("• ") || lower.hasPrefix("* ")) {
            let afterBullet = String(lower.dropFirst(2)).trimmingCharacters(in: .whitespaces)
            if actionStarts.contains(where: { afterBullet.hasPrefix($0) }) { return true }
        }

        return false
    }

    private func cleanTodoText(_ line: String) -> String {
        var text = line
        // Remove checkbox markers
        for prefix in ["- [ ] ", "- [x] ", "☐ ", "☑ ", "- ", "• ", "* "] {
            if text.hasPrefix(prefix) {
                text = String(text.dropFirst(prefix.count))
                break
            }
        }
        // Remove "todo:" / "task:" prefixes
        for prefix in ["todo:", "to-do:", "to do:", "action item:", "task:"] {
            if text.lowercased().hasPrefix(prefix) {
                text = String(text.dropFirst(prefix.count))
                break
            }
        }
        return text.trimmingCharacters(in: .whitespaces)
    }
}
