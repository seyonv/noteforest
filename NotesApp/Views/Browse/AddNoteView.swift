import SwiftUI

struct AddNoteView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var noteBody = ""
    let onSave: (String, String) -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button("Cancel") { dismiss() }
                    .buttonStyle(.plain)
                    .foregroundStyle(DesignTokens.textSecondary)

                Spacer()

                Text("New Note")
                    .font(DesignTokens.fontNoteTitle)

                Spacer()

                Button("Save") {
                    onSave(title, noteBody)
                    dismiss()
                }
                .buttonStyle(.plain)
                .foregroundStyle(DesignTokens.accent)
                .disabled(noteBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(DesignTokens.spacingComfortable)

            Divider()

            // Title field
            TextField("Title (optional)", text: $title)
                .font(DesignTokens.fontSectionHeader)
                .textFieldStyle(.plain)
                .padding(.horizontal, DesignTokens.spacingComfortable)
                .padding(.top, DesignTokens.spacingComfortable)

            // Body editor
            TextEditor(text: $noteBody)
                .font(DesignTokens.fontBody)
                .padding(.horizontal, DesignTokens.spacingTight)
                .scrollContentBackground(.hidden)

            Spacer(minLength: 0)
        }
        .frame(minWidth: 400, minHeight: 300)
        .background(DesignTokens.bgPrimary)
    }
}
