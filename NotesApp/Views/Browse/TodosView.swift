import SwiftUI

struct TodosView: View {
    @Binding var todos: [PossibleTodo]
    let onNavigateToNote: (UUID) -> Void

    private var pendingTodos: [PossibleTodo] {
        todos.filter { $0.status == .pending }
    }

    private var doneTodos: [PossibleTodo] {
        todos.filter { $0.status == .done }
    }

    var body: some View {
        if todos.isEmpty {
            VStack(spacing: DesignTokens.spacingDefault) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 32))
                    .foregroundStyle(DesignTokens.textTertiary)
                Text("No to-dos detected in your notes")
                    .font(DesignTokens.fontBody)
                    .foregroundStyle(DesignTokens.textTertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: DesignTokens.spacingComfortable) {
                    // Pending
                    if !pendingTodos.isEmpty {
                        Text("Possible To-Dos")
                            .font(DesignTokens.fontSectionHeader)
                            .foregroundStyle(DesignTokens.textPrimary)
                            .padding(.horizontal, DesignTokens.spacingComfortable)

                        ForEach(pendingTodos) { todo in
                            TodoRow(todo: todo) { action in
                                handleAction(action, todoID: todo.id)
                            } onNavigate: {
                                onNavigateToNote(todo.sourceNoteID)
                            }
                        }
                    }

                    // Done
                    if !doneTodos.isEmpty {
                        Text("Completed")
                            .font(DesignTokens.fontNoteTitle)
                            .foregroundStyle(DesignTokens.textTertiary)
                            .padding(.horizontal, DesignTokens.spacingComfortable)
                            .padding(.top, DesignTokens.spacingDefault)

                        ForEach(doneTodos) { todo in
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(DesignTokens.success)

                                Text(todo.text)
                                    .font(DesignTokens.fontBody)
                                    .foregroundStyle(DesignTokens.textTertiary)
                                    .strikethrough()
                            }
                            .padding(.horizontal, DesignTokens.spacingComfortable)
                            .padding(.vertical, 4)
                        }
                    }
                }
                .padding(.vertical, DesignTokens.spacingComfortable)
            }
        }
    }

    private func handleAction(_ action: TodoAction, todoID: UUID) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            if let index = todos.firstIndex(where: { $0.id == todoID }) {
                switch action {
                case .done:
                    todos[index].status = .done
                case .dismiss:
                    todos[index].status = .dismissed
                }
            }
        }
    }
}

enum TodoAction {
    case done
    case dismiss
}

struct TodoRow: View {
    let todo: PossibleTodo
    let onAction: (TodoAction) -> Void
    let onNavigate: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: DesignTokens.spacingDefault) {
            // Checkbox
            Button { onAction(.done) } label: {
                Image(systemName: "circle")
                    .font(.system(size: 20))
                    .foregroundStyle(DesignTokens.accent)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 4) {
                Text(todo.text)
                    .font(DesignTokens.fontBody)
                    .foregroundStyle(DesignTokens.textPrimary)

                Button {
                    onNavigate()
                } label: {
                    Text("from: \(todo.sourceNoteTitle)")
                        .font(DesignTokens.fontCaption)
                        .foregroundStyle(DesignTokens.textTertiary)
                }
                .buttonStyle(.plain)
            }

            Spacer()

            // "Not a to-do" button
            Button { onAction(.dismiss) } label: {
                Text("Not a to-do")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textTertiary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, DesignTokens.spacingComfortable)
        .padding(.vertical, DesignTokens.spacingTight)
        .background(DesignTokens.bgSecondary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusCard))
        .padding(.horizontal, DesignTokens.spacingTight)
    }
}
