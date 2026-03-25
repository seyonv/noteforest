import SwiftUI

struct NoteDetailView: View {
    let note: NoteEntry?
    @State private var isEditing = false
    @State private var editText = ""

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
                            } else {
                                editText = note.body
                            }
                            isEditing.toggle()
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(DesignTokens.accent)
                    }

                    // Category breadcrumb
                    if let category = note.category {
                        HStack(spacing: 4) {
                            Image(systemName: "folder")
                                .font(.system(size: 11))
                            Text(category.name)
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
}
