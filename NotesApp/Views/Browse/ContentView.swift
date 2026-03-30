import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var viewModel = ImportViewModel()
    @State private var selectedNoteID: UUID?
    @State private var showTodos = false
    @State private var isAddingNote = false
    @State private var showCommandPalette = false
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
        .focusedSceneValue(\.showCommandPalette, $showCommandPalette)
        .onAppear {
            if !allNotes.isEmpty && viewModel.treeViewModel.roots.isEmpty {
                viewModel.rebuildTreeFromDatabase(categories: Array(allCategories))
            }
        }
    }

    // MARK: - Browse View

    @ViewBuilder
    private var browseView: some View {
        #if os(macOS)
        NavigationSplitView {
            sidebar
                .frame(minWidth: DesignTokens.sidebarWidth)
        } content: {
            contentPanel
        } detail: {
            detailPanel
        }
        .navigationSplitViewStyle(.balanced)
        .overlay {
            if showCommandPalette {
                // Dimmed background
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture { showCommandPalette = false }

                // Command palette centered near top
                VStack {
                    CommandPaletteView(
                        isPresented: $showCommandPalette,
                        allNotes: allNotes,
                        allCategories: Array(allCategories),
                        treeRoots: viewModel.treeViewModel.roots,
                        onSelectNote: { noteID in
                            showTodos = false
                            isAddingNote = false
                            selectedNoteID = noteID
                        },
                        onSelectCategory: { categoryID in
                            showTodos = false
                            isAddingNote = false
                            viewModel.treeViewModel.selectCategory(categoryID)
                        },
                        onAction: { action in
                            handlePaletteAction(action)
                        }
                    )
                    .padding(.top, 80)
                    Spacer()
                }
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .animation(.spring(response: 0.2, dampingFraction: 0.9), value: showCommandPalette)
        #else
        NavigationStack {
            sidebar
                .navigationDestination(for: UUID.self) { categoryID in
                    let notes = notesForCategory(categoryID)
                    NoteListView(notes: notes, selectedNoteID: $selectedNoteID)
                        .navigationTitle(allCategories.first { $0.id == categoryID }?.name ?? "Notes")
                }
        }
        #endif
    }

    // MARK: - Content panel (middle column)

    @ViewBuilder
    private var contentPanel: some View {
        if showTodos {
            TodosView(todos: $todos) { noteID in
                showTodos = false
                selectedNoteID = noteID
            }
        } else if let categoryID = viewModel.treeViewModel.selectedCategoryID,
                  let categoryName = selectedCategoryName {
            CategoryDetailView(
                categoryName: categoryName,
                notes: notesForCategory(categoryID),
                selectedNoteID: $selectedNoteID
            )
        } else {
            NoteListView(
                notes: allNotes,
                selectedNoteID: $selectedNoteID
            )
        }
    }

    // MARK: - Detail panel (right column) — shows note OR new note editor

    @ViewBuilder
    private var detailPanel: some View {
        if isAddingNote {
            inlineNoteEditor
        } else {
            NoteDetailView(note: selectedNote) {
                selectedNoteID = nil
            }
        }
    }

    private var inlineNoteEditor: some View {
        VStack(spacing: 0) {
            HStack {
                Text("New Note")
                    .font(DesignTokens.fontSectionHeader)
                    .foregroundStyle(DesignTokens.textPrimary)
                Spacer()
                Button("Cancel") {
                    isAddingNote = false
                }
                .buttonStyle(.plain)
                .foregroundStyle(DesignTokens.textSecondary)
            }
            .padding(DesignTokens.spacingComfortable)

            Divider()

            InlineNoteEditorFields { title, body in
                viewModel.addNote(title: title, body: body, modelContext: modelContext)
                isAddingNote = false
            }
        }
        .background(DesignTokens.bgPrimary)
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            sidebarRow(
                icon: "note.text",
                label: "All Notes",
                count: allNotes.count,
                isSelected: viewModel.treeViewModel.selectedCategoryID == nil && !showTodos
            ) {
                showTodos = false
                isAddingNote = false
                viewModel.treeViewModel.selectCategory(nil)
            }

            sidebarRow(
                icon: "checklist",
                label: "Possible To-Dos",
                count: todos.filter { $0.status == .pending }.count,
                isSelected: showTodos,
                accentBadge: true
            ) {
                showTodos = true
                isAddingNote = false
                viewModel.treeViewModel.selectCategory(nil)
                extractTodos()
            }

            Divider()
                .padding(.vertical, DesignTokens.spacingTight)

            if !viewModel.treeViewModel.roots.isEmpty {
                TreeView(viewModel: viewModel.treeViewModel)
            } else {
                Text("No categories yet")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textTertiary)
                    .padding()
            }

            Spacer()

            Divider()

            HStack(spacing: DesignTokens.spacingDefault) {
                Button {
                    isAddingNote = true
                    showTodos = false
                    selectedNoteID = nil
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
        // Clear showTodos when a tree category is selected
        .onChange(of: viewModel.treeViewModel.selectedCategoryID) {
            if viewModel.treeViewModel.selectedCategoryID != nil {
                showTodos = false
                isAddingNote = false
            }
        }
    }

    // MARK: - Sidebar row helper

    private func sidebarRow(
        icon: String, label: String, count: Int,
        isSelected: Bool, accentBadge: Bool = false,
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

    // MARK: - Palette action handler

    private func handlePaletteAction(_ action: PaletteAction) {
        switch action {
        case .newNote:
            isAddingNote = true
            showTodos = false
            selectedNoteID = nil
        case .importNotes:
            viewModel.phase = .ready
        case .showAllNotes:
            showTodos = false
            isAddingNote = false
            viewModel.treeViewModel.selectCategory(nil)
        case .showTodos:
            showTodos = true
            isAddingNote = false
            viewModel.treeViewModel.selectCategory(nil)
            extractTodos()
        }
    }

    // MARK: - Note filtering (matches by ID first, then by category name as fallback)

    private func notesForCategory(_ categoryID: UUID) -> [NoteEntry] {
        // Try matching by ID first
        let byID = allNotes.filter { $0.category?.id == categoryID }
        if !byID.isEmpty { return byID }

        // Fallback: match by category name (handles ID mismatches)
        guard let name = selectedCategoryName else { return [] }
        return allNotes.filter { $0.category?.name.lowercased() == name.lowercased() }
    }

    private func extractTodos() {
        let extractor = TodoExtractor()
        let extracted = extractor.extractTodos(from: Array(allNotes))
        for item in extracted {
            if !todos.contains(where: { $0.text.lowercased() == item.text.lowercased() }) {
                todos.append(item)
            }
        }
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

// MARK: - Inline note editor (replaces modal)

struct InlineNoteEditorFields: View {
    @State private var title = ""
    @State private var noteBody = ""
    let onSave: (String, String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField("Title (optional)", text: $title)
                .font(DesignTokens.fontSectionHeader)
                .textFieldStyle(.plain)
                .padding(.horizontal, DesignTokens.spacingComfortable)
                .padding(.top, DesignTokens.spacingComfortable)

            TextEditor(text: $noteBody)
                .font(DesignTokens.fontBody)
                .padding(.horizontal, DesignTokens.spacingTight)
                .scrollContentBackground(.hidden)

            HStack {
                Spacer()
                Button("Save Note") {
                    onSave(title, noteBody)
                    title = ""
                    noteBody = ""
                }
                .buttonStyle(.borderedProminent)
                .tint(DesignTokens.accent)
                .disabled(noteBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(DesignTokens.spacingComfortable)
        }
        .background(DesignTokens.bgPrimary)
    }
}
