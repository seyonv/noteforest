import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var viewModel = ImportViewModel()
    @State private var selectedNoteID: UUID?
    @Query(sort: \NoteEntry.importedAt, order: .reverse) private var allNotes: [NoteEntry]
    @Query(sort: \CategoryNode.sortOrder) private var allCategories: [CategoryNode]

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
            // Sidebar: category tree
            sidebar
                .frame(minWidth: DesignTokens.sidebarWidth)
        } content: {
            // Category detail with Organized/Original toggle
            if let categoryID = viewModel.treeViewModel.selectedCategoryID,
               let categoryName = selectedCategoryName {
                CategoryDetailView(
                    categoryName: categoryName,
                    notes: notesForSelection,
                    selectedNoteID: $selectedNoteID
                )
            } else {
                // All notes — plain list
                NoteListView(
                    notes: notesForSelection,
                    selectedNoteID: $selectedNoteID
                )
            }
        } detail: {
            // Note detail
            NoteDetailView(note: selectedNote)
        }
        .navigationSplitViewStyle(.balanced)
        #else
        NavigationStack {
            sidebar
                .navigationDestination(for: UUID.self) { categoryID in
                    let notes = allNotes.filter { $0.category?.id == categoryID }
                    NoteListView(notes: notes, selectedNoteID: $selectedNoteID)
                        .navigationTitle(allCategories.first { $0.id == categoryID }?.name ?? "Notes")
                }
        }
        #endif
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // "All Notes" link
            HStack {
                Image(systemName: "note.text")
                    .foregroundStyle(DesignTokens.textSecondary)
                Text("All Notes")
                    .font(DesignTokens.fontTreeNode)
                Spacer()
                Text("\(allNotes.count)")
                    .font(DesignTokens.fontBadge)
                    .foregroundStyle(DesignTokens.textTertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(DesignTokens.bgSecondary)
                    .clipShape(Capsule())
            }
            .padding(.horizontal, DesignTokens.spacingDefault)
            .padding(.vertical, DesignTokens.spacingTight)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.radiusBadge)
                    .fill(viewModel.treeViewModel.selectedCategoryID == nil ? DesignTokens.accentSubtle : Color.clear)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                viewModel.treeViewModel.selectCategory(nil)
            }

            Divider()
                .padding(.vertical, DesignTokens.spacingTight)

            // Category tree
            if !viewModel.treeViewModel.roots.isEmpty {
                TreeView(viewModel: viewModel.treeViewModel)
            } else {
                // Load from SwiftData if tree view model is empty (return visit)
                Text("No categories yet")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textTertiary)
                    .padding()
            }

            Spacer()

            // Import more button
            Divider()
            Button {
                viewModel.phase = .ready
            } label: {
                Label("Import More Notes", systemImage: "plus.circle")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textSecondary)
            }
            .buttonStyle(.plain)
            .padding(DesignTokens.spacingDefault)
        }
        .background(DesignTokens.bgSecondary)
    }

    // MARK: - Helpers

    private var notesForSelection: [NoteEntry] {
        if let categoryID = viewModel.treeViewModel.selectedCategoryID {
            return allNotes.filter { $0.category?.id == categoryID }
        }
        return allNotes
    }

    private var selectedCategoryName: String? {
        guard let id = viewModel.treeViewModel.selectedCategoryID else { return nil }
        // Check tree view model first (during/after import)
        if let name = findNodeName(id, in: viewModel.treeViewModel.roots) {
            return name
        }
        // Fall back to SwiftData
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
