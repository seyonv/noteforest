import SwiftUI

struct StreamingProgressView: View {
    @Bindable var viewModel: ImportViewModel

    var body: some View {
        HStack(spacing: 0) {
            #if os(macOS)
            // Left panel: progress info (35%)
            progressPanel
                .frame(maxWidth: .infinity)
                .frame(minWidth: 200)

            Divider()

            // Right panel: growing tree (65%)
            treePanel
                .frame(maxWidth: .infinity)
                .frame(minWidth: 300)
            #else
            // Mobile: full-screen tree with progress overlay
            ZStack(alignment: .top) {
                treePanel
                progressOverlay
            }
            #endif
        }
        .background(DesignTokens.bgPrimary)
    }

    // MARK: - Left panel (desktop)

    private var progressPanel: some View {
        VStack(spacing: DesignTokens.spacingSection) {
            Spacer()

            VStack(spacing: DesignTokens.spacingDefault) {
                Text("Organizing your notes...")
                    .font(DesignTokens.fontSectionHeader)
                    .foregroundStyle(DesignTokens.textPrimary)

                Text("\(viewModel.totalCategorized) of \(viewModel.parsedNotes.count) notes")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundStyle(DesignTokens.accent)
                    .contentTransition(.numericText())

                ProgressView(value: viewModel.treeViewModel.progress)
                    .tint(DesignTokens.accent)
                    .frame(maxWidth: 200)
            }

            // Live category count
            VStack(spacing: 4) {
                Text("\(viewModel.treeViewModel.roots.count)")
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .foregroundStyle(DesignTokens.textPrimary)
                    .contentTransition(.numericText())
                Text("categories discovered")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textSecondary)
            }

            Spacer()
        }
        .padding(DesignTokens.spacingSection)
        .background(DesignTokens.bgSecondary)
    }

    // MARK: - Right panel: tree

    private var treePanel: some View {
        TreeView(viewModel: viewModel.treeViewModel)
    }

    // MARK: - Mobile overlay

    private var progressOverlay: some View {
        HStack {
            Text("\(viewModel.totalCategorized)/\(viewModel.parsedNotes.count)")
                .font(DesignTokens.fontBadge)
                .foregroundStyle(DesignTokens.textPrimary)

            ProgressView(value: viewModel.treeViewModel.progress)
                .tint(DesignTokens.accent)
                .frame(maxWidth: 100)
        }
        .padding(DesignTokens.spacingTight)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .padding(.top, DesignTokens.spacingTight)
    }
}
