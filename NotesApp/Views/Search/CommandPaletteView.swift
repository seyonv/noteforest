import SwiftUI
import SwiftData

// COMMAND PALETTE (⌘K):
//
//   ┌──────────────────────────────────────┐
//   │  🔍  Search notes, categories...     │
//   ├──────────────────────────────────────┤
//   │  NOTES                               │
//   │    Poker Session Notes         match │
//   │    Key reflections from poker  match │
//   │  CATEGORIES                          │
//   │    📁 Poker > Preflop               │
//   │    📁 Work & Projects               │
//   │  ACTIONS                             │
//   │    ✏️  New Note                      │
//   │    📥  Import Notes                  │
//   └──────────────────────────────────────┘

enum PaletteResult: Identifiable {
    case note(id: UUID, title: String, preview: String, categoryName: String?)
    case category(id: UUID, name: String, noteCount: Int, depth: Int)
    case action(name: String, icon: String, action: PaletteAction)

    var id: String {
        switch self {
        case .note(let id, _, _, _): return "note-\(id)"
        case .category(let id, _, _, _): return "cat-\(id)"
        case .action(let name, _, _): return "action-\(name)"
        }
    }
}

enum PaletteAction {
    case newNote
    case importNotes
    case showAllNotes
    case showTodos
}

struct CommandPaletteView: View {
    @Binding var isPresented: Bool
    @State private var query = ""
    @FocusState private var isFocused: Bool

    let allNotes: [NoteEntry]
    let allCategories: [CategoryNode]
    let treeRoots: [TreeNodeState]

    let onSelectNote: (UUID) -> Void
    let onSelectCategory: (UUID) -> Void
    let onAction: (PaletteAction) -> Void

    private var results: [PaletteResult] {
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            return defaultResults
        }
        return searchResults
    }

    private var defaultResults: [PaletteResult] {
        var items: [PaletteResult] = []

        // Actions first
        items.append(.action(name: "New Note", icon: "square.and.pencil", action: .newNote))
        items.append(.action(name: "Import Notes", icon: "square.and.arrow.down", action: .importNotes))
        items.append(.action(name: "All Notes", icon: "note.text", action: .showAllNotes))
        items.append(.action(name: "Possible To-Dos", icon: "checklist", action: .showTodos))

        // Recent notes (top 5)
        for note in allNotes.prefix(5) {
            items.append(.note(
                id: note.id,
                title: note.title,
                preview: String(note.body.prefix(80)).replacingOccurrences(of: "\n", with: " "),
                categoryName: note.category?.name
            ))
        }

        return items
    }

    private var searchResults: [PaletteResult] {
        let q = query.lowercased()
        var items: [PaletteResult] = []

        // Search notes (title + body)
        let matchingNotes = allNotes.filter {
            $0.title.lowercased().contains(q) || $0.body.lowercased().contains(q)
        }
        for note in matchingNotes.prefix(10) {
            let preview = findMatchingLine(in: note.body, query: q)
            items.append(.note(
                id: note.id,
                title: note.title,
                preview: preview,
                categoryName: note.category?.name
            ))
        }

        // Search categories
        let matchingCategories = flattenCategories(treeRoots).filter {
            $0.name.lowercased().contains(q)
        }
        for cat in matchingCategories.prefix(5) {
            items.append(.category(
                id: cat.id,
                name: cat.name,
                noteCount: cat.noteCount,
                depth: cat.depth
            ))
        }

        // Search actions
        let actions: [(String, String, PaletteAction)] = [
            ("New Note", "square.and.pencil", .newNote),
            ("Import Notes", "square.and.arrow.down", .importNotes),
            ("All Notes", "note.text", .showAllNotes),
            ("Possible To-Dos", "checklist", .showTodos),
        ]
        for (name, icon, action) in actions where name.lowercased().contains(q) {
            items.append(.action(name: name, icon: icon, action: action))
        }

        return items
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search field
            HStack(spacing: DesignTokens.spacingTight) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(DesignTokens.textTertiary)
                    .font(.system(size: 16))

                TextField("Search notes, categories, actions...", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .focused($isFocused)
                    .onSubmit { selectFirst() }

                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DesignTokens.textTertiary)
                    }
                    .buttonStyle(.plain)
                }

                Text("esc")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(DesignTokens.textTertiary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(DesignTokens.bgSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: 3))
            }
            .padding(DesignTokens.spacingComfortable)

            Divider()

            // Results
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    // Group by type
                    let noteResults = results.filter { if case .note = $0 { return true }; return false }
                    let catResults = results.filter { if case .category = $0 { return true }; return false }
                    let actionResults = results.filter { if case .action = $0 { return true }; return false }

                    if !actionResults.isEmpty {
                        sectionHeader("Actions")
                        ForEach(actionResults) { item in resultRow(item) }
                    }

                    if !noteResults.isEmpty {
                        sectionHeader("Notes")
                        ForEach(noteResults) { item in resultRow(item) }
                    }

                    if !catResults.isEmpty {
                        sectionHeader("Categories")
                        ForEach(catResults) { item in resultRow(item) }
                    }

                    if results.isEmpty {
                        Text("No results for \"\(query)\"")
                            .font(DesignTokens.fontBody)
                            .foregroundStyle(DesignTokens.textTertiary)
                            .padding()
                    }
                }
                .padding(.vertical, DesignTokens.spacingTight)
            }
            .frame(maxHeight: 350)
        }
        .frame(width: 520)
        .background(.ultraThinMaterial)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusModal))
        .shadow(color: .black.opacity(0.2), radius: 20, y: 10)
        .onAppear { isFocused = true }
        .onExitCommand { isPresented = false }
    }

    // MARK: - Row views

    private func sectionHeader(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(DesignTokens.textTertiary)
            .padding(.horizontal, DesignTokens.spacingComfortable)
            .padding(.top, DesignTokens.spacingTight)
            .padding(.bottom, 2)
    }

    private func resultRow(_ item: PaletteResult) -> some View {
        Button {
            select(item)
        } label: {
            HStack(spacing: DesignTokens.spacingDefault) {
                switch item {
                case .note(_, let title, let preview, let categoryName):
                    Image(systemName: "doc.text")
                        .foregroundStyle(DesignTokens.textTertiary)
                        .frame(width: 20)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .font(DesignTokens.fontNoteTitle)
                            .foregroundStyle(DesignTokens.textPrimary)
                            .lineLimit(1)
                        HStack(spacing: 4) {
                            if let cat = categoryName {
                                Text(cat)
                                    .font(DesignTokens.fontCaption)
                                    .foregroundStyle(DesignTokens.accent)
                            }
                            Text(preview)
                                .font(DesignTokens.fontCaption)
                                .foregroundStyle(DesignTokens.textTertiary)
                                .lineLimit(1)
                        }
                    }

                case .category(_, let name, let count, _):
                    Image(systemName: "folder")
                        .foregroundStyle(DesignTokens.accent)
                        .frame(width: 20)
                    Text(name)
                        .font(DesignTokens.fontTreeNode)
                        .foregroundStyle(DesignTokens.textPrimary)
                    Spacer()
                    Text("\(count)")
                        .font(DesignTokens.fontBadge)
                        .foregroundStyle(DesignTokens.textTertiary)

                case .action(let name, let icon, _):
                    Image(systemName: icon)
                        .foregroundStyle(DesignTokens.accent)
                        .frame(width: 20)
                    Text(name)
                        .font(DesignTokens.fontTreeNode)
                        .foregroundStyle(DesignTokens.textPrimary)
                }

                Spacer()
            }
            .padding(.horizontal, DesignTokens.spacingComfortable)
            .padding(.vertical, DesignTokens.spacingTight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(Color.clear)
    }

    // MARK: - Helpers

    private func select(_ item: PaletteResult) {
        isPresented = false
        switch item {
        case .note(let id, _, _, _):
            onSelectNote(id)
        case .category(let id, _, _, _):
            onSelectCategory(id)
        case .action(_, _, let action):
            onAction(action)
        }
    }

    private func selectFirst() {
        if let first = results.first {
            select(first)
        }
    }

    private func findMatchingLine(in body: String, query: String) -> String {
        let lines = body.components(separatedBy: .newlines)
        if let matchingLine = lines.first(where: { $0.lowercased().contains(query) }) {
            return String(matchingLine.trimmingCharacters(in: .whitespaces).prefix(100))
        }
        return String(body.prefix(80)).replacingOccurrences(of: "\n", with: " ")
    }

    private func flattenCategories(_ nodes: [TreeNodeState]) -> [TreeNodeState] {
        var flat: [TreeNodeState] = []
        for node in nodes {
            flat.append(node)
            flat.append(contentsOf: flattenCategories(node.children))
        }
        return flat
    }
}
