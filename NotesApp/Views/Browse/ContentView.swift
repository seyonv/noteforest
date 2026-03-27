import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var viewModel = ImportViewModel()
    @State private var selectedNoteID: UUID?
    @State private var showAddNote = false
    @State private var showTodos = false
    @State private var todos: [PossibleTodo] = []
    @Query(sort: \NoteEntry.importedAt, order: .reverse) private var allNotes: [NoteEntry]
    @Query(sort: \CategoryNode.sortOrder) private var allCategories: [CategoryNode]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        Group {
            switch viewModel.phase {
            case .ready:
                ImportSelectorView(viewModel: viewModel)

            case .importing:
                StreamingProgressView(viewModel: viewModel)

            case .celebration:
                CelebrationView(viewModel: viewModel)

            case .browsing:
                browseView
            }
        }
        .animation(.easeInOut(duration: 0.3), value: viewModel.phase)
    }

    // MARK: - Browse View

    @ViewBuilder
    private var browseView: some View {
        #if os(macOS)
        NavigationSplitView {
            sidebar
                .frame(minWidth: DesignTokens.sidebarWidth)
        } content: {
            if showTodos {
                TodosView(todos: $todos) { noteID in
                    showTodos = false
                    selectedNoteID = noteID
                }
            } else if let _ = viewModel.treeViewModel.selectedCategoryID,
                      let categoryName = selectedCategoryName {
                CategoryDetailView(
                    categoryName: categoryName,
                    notes: notesForSelection,
                    selectedNoteID: $selectedNoteID
                )
            } else {
                NoteListView(
                    notes: notesForSelection,
                    selectedNoteID: $selectedNoteID
                )
            }
        } detail: {
            NoteDetailView(note: selectedNote)
        }
        .navigationSplitViewStyle(.balanced)
        .sheet(isPresented: $showAddNote) {
            AddNoteView { title, body in
                viewModel.addNote(title: title, body: body, modelContext: modelContext)
            }
        }
        #else
        NavigationStack {
            sidebar
                .navigationDestination(for: UUID.self) { categoryID in
                    let notes = allNotes.filter { $0.category?.id == categoryID }
                    NoteListView(notes: notes, selectedNoteID: $selectedNoteID)
                        .navigationTitle(allCategories.first { $0.id == categoryID }?.name ?? "Notes")
                }
        }
        .sheet(isPresented: $showAddNote) {
            AddNoteView { title, body in
                viewModel.addNote(title: title, body: body, modelContext: modelContext)
            }
        }
        #endif
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // "All Notes" link
            sidebarRow(
                icon: "note.text",
                label: "All Notes",
                count: allNotes.count,
                isSelected: viewModel.treeViewModel.selectedCategoryID == nil && !showTodos
            ) {
                showTodos = false
                viewModel.treeViewModel.selectCategory(nil)
            }

            // "Possible To-Dos" link
            sidebarRow(
                icon: "checklist",
                label: "Possible To-Dos",
                count: todos.filter { $0.status == .pending }.count,
                isSelected: showTodos,
                accentBadge: true
            ) {
                showTodos = true
                viewModel.treeViewModel.selectCategory(nil)
                extractTodos()
            }

            Divider()
                .padding(.vertical, DesignTokens.spacingTight)

            // Category tree
            if !viewModel.treeViewModel.roots.isEmpty {
                TreeView(viewModel: viewModel.treeViewModel)
            } else {
                Text("No categories yet")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textTertiary)
                    .padding()
            }

            Spacer()

            // Bottom actions
            Divider()

            HStack(spacing: DesignTokens.spacingDefault) {
                Button {
                    showAddNote = true
                } label: {
                    Label("New Note", systemImage: "square.and.pencil")
                        .font(DesignTokens.fontCaption)
                        .foregroundStyle(DesignTokens.accent)
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    viewModel.phase = .ready
                } label: {
                    Label("Import", systemImage: "square.and.arrow.down")
                        .font(DesignTokens.fontCaption)
                        .foregroundStyle(DesignTokens.textSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(DesignTokens.spacingDefault)
        }
        .background(DesignTokens.bgSecondary)
        .onAppear { extractTodos() }
        .onChange(of: allNotes.count) { extractTodos() }
    }

    // MARK: - Sidebar row helper

    private func sidebarRow(
        icon: String,
        label: String,
        count: Int,
        isSelected: Bool,
        accentBadge: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        HStack {
            Image(systemName: icon)
                .foregroundStyle(accentBadge && count > 0 ? DesignTokens.accent : DesignTokens.textSecondary)
            Text(label)
                .font(DesignTokens.fontTreeNode)
            Spacer()
            if count > 0 {
                Text("\(count)")
                    .font(DesignTokens.fontBadge)
                    .foregroundStyle(accentBadge ? .white : DesignTokens.textTertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(accentBadge ? DesignTokens.accent : DesignTokens.bgSecondary)
                    .clipShape(Capsule())
            }
        }
        .padding(.horizontal, DesignTokens.spacingDefault)
        .padding(.vertical, DesignTokens.spacingTight)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.radiusBadge)
                .fill(isSelected ? DesignTokens.accentSubtle : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture { action() }
    }

    // MARK: - Helpers

    private func extractTodos() {
        let extractor = TodoExtractor()
        let extracted = extractor.extractTodos(from: Array(allNotes))
        // Preserve status of existing todos
        for extracted in extracted {
            if !todos.contains(where: { $0.text.lowercased() == extracted.text.lowercased() }) {
                todos.append(extracted)
            }
        }
    }

    private var notesForSelection: [NoteEntry] {
        if let categoryID = viewModel.treeViewModel.selectedCategoryID {
            return allNotes.filter { $0.category?.id == categoryID }
        }
        return allNotes
    }

    private var selectedCategoryName: String? {
        guard let id = viewModel.treeViewModel.selectedCategoryID else { return nil }
        if let name = findNodeName(id, in: viewModel.treeViewModel.roots) {
            return name
        }
        return allCategories.first { $0.id == id }?.name
    }

    private func findNodeName(_ id: UUID, in nodes: [TreeNodeState]) -> String? {
        for node in nodes {
            if node.id == id { return node.name }
            if let found = findNodeName(id, in: node.children) { return found }
        }
        return nil
    }

    private var selectedNote: NoteEntry? {
        guard let id = selectedNoteID else { return nil }
        return allNotes.first { $0.id == id }
    }
}
