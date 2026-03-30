import SwiftUI
import SwiftData

// MENU BAR QUICK CAPTURE:
//
//   ⌥⌘N or click menu bar icon → popover with text field
//   Type note → Enter → saved + auto-categorized in background
//   Silent success. Note appears in tree next time you look.
//
//   ┌─────────────────────────────┐
//   │  ✏️  Quick Note             │
//   │  ┌───────────────────────┐  │
//   │  │ Type your note...     │  │
//   │  │                       │  │
//   │  └───────────────────────┘  │
//   │           [Save ↩]         │
//   └─────────────────────────────┘

struct MenuBarCaptureView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var noteText = ""
    @State private var saved = false
    @State private var savedCategory = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingDefault) {
            // Header
            HStack {
                Image(systemName: "square.and.pencil")
                    .foregroundStyle(DesignTokens.accent)
                Text("Quick Note")
                    .font(DesignTokens.fontNoteTitle)
                    .foregroundStyle(DesignTokens.textPrimary)
            }

            // Text input
            TextEditor(text: $noteText)
                .font(DesignTokens.fontBody)
                .frame(minHeight: 80, maxHeight: 150)
                .scrollContentBackground(.hidden)
                .padding(DesignTokens.spacingTight)
                .background(DesignTokens.bgSecondary)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusCard))
                .focused($isFocused)

            // Save button + status
            HStack {
                if saved {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(DesignTokens.success)
                        Text("Saved to \(savedCategory)")
                            .font(DesignTokens.fontCaption)
                            .foregroundStyle(DesignTokens.success)
                    }
                    .transition(.opacity)
                }

                Spacer()

                Text("⌥⌘N")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(DesignTokens.textTertiary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
                    .background(DesignTokens.bgSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: 3))

                Button("Save") {
                    saveNote()
                }
                .keyboardShortcut(.return, modifiers: [])
                .buttonStyle(.borderedProminent)
                .tint(DesignTokens.accent)
                .controlSize(.small)
                .disabled(noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(DesignTokens.spacingComfortable)
        .frame(width: 300)
        .onAppear { isFocused = true }
    }

    private func saveNote() {
        let text = noteText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        // Extract title from first line, rest is body
        let lines = text.components(separatedBy: .newlines)
        let title = String(lines.first ?? "Untitled")
        let body = lines.dropFirst().joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)

        // Create note entry
        let entry = NoteEntry(
            sourceFilename: "quicknote-\(UUID().uuidString.prefix(8)).md",
            title: title.isEmpty ? "Untitled" : title,
            body: body.isEmpty ? text : body
        )

        // Categorize
        let parsed = ParsedNote(title: entry.title, body: entry.body, sourceFilename: entry.sourceFilename, originalCreatedAt: nil)
        let categorizer = LocalCategorizer()
        let path = categorizer.categorizeOne(parsed)

        // Find or create category
        let category = findOrCreateCategory(path: path)
        entry.category = category
        savedCategory = path.joined(separator: " > ")

        modelContext.insert(entry)
        try? modelContext.save()

        // Show success, then clear
        withAnimation { saved = true }
        noteText = ""

        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation { saved = false }
        }
    }

    private func findOrCreateCategory(path: [String]) -> CategoryNode? {
        guard !path.isEmpty else { return nil }

        let descriptor = FetchDescriptor<CategoryNode>()
        let allCategories = (try? modelContext.fetch(descriptor)) ?? []

        var parent: CategoryNode? = nil
        for (depth, name) in path.enumerated() {
            if let existing = allCategories.first(where: {
                $0.name.lowercased() == name.lowercased() && $0.depth == depth && $0.parent?.id == parent?.id
            }) {
                parent = existing
            } else {
                let newCategory = CategoryNode(name: name, depth: depth, parent: parent)
                modelContext.insert(newCategory)
                parent = newCategory
            }
        }

        return parent
    }
}
