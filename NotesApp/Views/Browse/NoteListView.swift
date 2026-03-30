import SwiftUI
import SwiftData

struct NoteListView: View {
    let notes: [NoteEntry]
    @Binding var selectedNoteID: UUID?
    @Environment(\.modelContext) private var modelContext
    @State private var noteToDelete: NoteEntry?
    @State private var showDeleteConfirm = false

    var body: some View {
        if notes.isEmpty {
            VStack(spacing: DesignTokens.spacingDefault) {
                Text("No notes in this category")
                    .font(DesignTokens.fontBody)
                    .foregroundStyle(DesignTokens.textTertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(notes, id: \.id) { note in
                        NoteRowView(
                            note: note,
                            isSelected: selectedNoteID == note.id
                        )
                        .onTapGesture { selectedNoteID = note.id }
                        .contextMenu {
                            Button(role: .destructive) {
                                noteToDelete = note
                                showDeleteConfirm = true
                            } label: {
                                Label("Delete Note", systemImage: "trash")
                            }
                        }

                        if note.id != notes.last?.id {
                            Divider()
                                .padding(.leading, DesignTokens.spacingComfortable)
                        }
                    }
                }
                .padding(.vertical, DesignTokens.spacingTight)
            }
            .alert("Delete Note?", isPresented: $showDeleteConfirm) {
                Button("Cancel", role: .cancel) { noteToDelete = nil }
                Button("Delete", role: .destructive) { performDelete() }
            } message: {
                if let note = noteToDelete {
                    Text("Delete \"\(note.title)\"? This cannot be undone.")
                }
            }
        }
    }

    private func performDelete() {
        guard let note = noteToDelete else { return }
        if selectedNoteID == note.id {
            selectedNoteID = nil
        }
        modelContext.delete(note)
        try? modelContext.save()
        noteToDelete = nil
    }
}

struct NoteRowView: View {
    let note: NoteEntry
    let isSelected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(note.title)
                .font(DesignTokens.fontNoteTitle)
                .foregroundStyle(DesignTokens.textPrimary)
                .lineLimit(1)

            Text(note.body.prefix(100).replacingOccurrences(of: "\n", with: " "))
                .font(DesignTokens.fontPreview)
                .foregroundStyle(DesignTokens.textSecondary)
                .lineLimit(2)

            Text(note.originalCreatedAt ?? note.importedAt, style: .relative)
                .font(DesignTokens.fontCaption)
                .foregroundStyle(DesignTokens.textTertiary)
        }
        .padding(.horizontal, DesignTokens.spacingComfortable)
        .padding(.vertical, DesignTokens.spacingTight)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.radiusBadge)
                .fill(isSelected ? DesignTokens.accentSubtle : Color.clear)
        )
        .contentShape(Rectangle())
    }
}
