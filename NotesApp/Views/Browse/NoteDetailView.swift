import SwiftUI

struct NoteDetailView: View {
    let note: NoteEntry?
    var onDelete: (() -> Void)?
    @State private var isEditing = false
    @State private var editText = ""
    @State private var showDeleteConfirm = false
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        if let note {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.spacingComfortable) {
                    // Header
                    HStack {
                        Text(note.title)
                            .font(DesignTokens.fontSectionHeader)
                            .foregroundStyle(DesignTokens.textPrimary)

                        Spacer()

                        Button(isEditing ? "Done" : "Edit") {
                            if isEditing {
                                note.body = editText
                                note.updatedAt = Date()
                                try? modelContext.save()
                            } else {
                                editText = note.body
                            }
                            isEditing.toggle()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(DesignTokens.accent)

                        Button {
                            showDeleteConfirm = true
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(DesignTokens.textTertiary)
                        }
                        .buttonStyle(.plain)
                    }

                    // Category breadcrumb
                    if let category = note.category {
                        HStack(spacing: 4) {
                            Image(systemName: "folder")
                                .font(.system(size: 11))
                            Text(categoryBreadcrumb(category))
                                .font(DesignTokens.fontCaption)
                        }
                        .foregroundStyle(DesignTokens.textTertiary)
                    }

                    // Date
                    if let created = note.originalCreatedAt {
                        Text(created, style: .date)
                            .font(DesignTokens.fontCaption)
                            .foregroundStyle(DesignTokens.textTertiary)
                    }

                    Divider()

                    // Content
                    if isEditing {
                        TextEditor(text: $editText)
                            .font(.system(.body, design: .monospaced))
                            .frame(minHeight: 300)
                            .scrollContentBackground(.hidden)
                    } else {
                        Text(note.body)
                            .font(DesignTokens.fontBody)
                            .foregroundStyle(DesignTokens.textPrimary)
                            .textSelection(.enabled)
                    }
                }
                .padding(DesignTokens.spacingSection)
            }
            .background(DesignTokens.bgPrimary)
            .alert("Delete Note?", isPresented: $showDeleteConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    modelContext.delete(note)
                    try? modelContext.save()
                    onDelete?()
                }
            } message: {
                Text("Delete \"\(note.title)\"? This cannot be undone.")
            }
        } else {
            VStack {
                Text("Select a note to view it")
                    .font(DesignTokens.fontBody)
                    .foregroundStyle(DesignTokens.textTertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DesignTokens.bgPrimary)
        }
    }

    private func categoryBreadcrumb(_ category: CategoryNode) -> String {
        var parts: [String] = [category.name]
        var current = category.parent
        while let parent = current {
            parts.insert(parent.name, at: 0)
            current = parent.parent
        }
        return parts.joined(separator: " > ")
    }
}
