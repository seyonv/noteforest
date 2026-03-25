import SwiftUI

struct CelebrationView: View {
    @Bindable var viewModel: ImportViewModel

    private var categoryCount: Int {
        countCategories(viewModel.treeViewModel.roots)
    }

    private var maxDepth: Int {
        maxTreeDepth(viewModel.treeViewModel.roots)
    }

    private var largestCategory: (name: String, count: Int)? {
        findLargest(viewModel.treeViewModel.roots)
    }

    var body: some View {
        VStack(spacing: DesignTokens.spacingSection) {
            Spacer()

            // Main stat
            VStack(spacing: DesignTokens.spacingDefault) {
                Text("\(viewModel.parsedNotes.count) notes organized into \(categoryCount) categories")
                    .font(DesignTokens.fontCelebration)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .multilineTextAlignment(.center)

                // Detail line
                if let largest = largestCategory {
                    Text("Largest category: \(largest.name) (\(largest.count) notes) · \(maxDepth) depth levels")
                        .font(DesignTokens.fontBody)
                        .foregroundStyle(DesignTokens.textSecondary)
                }
            }

            Button("Browse Your Notes") {
                viewModel.skipToBrowsing()
            }
            .buttonStyle(.borderedProminent)
            .tint(DesignTokens.accent)
            .controlSize(.large)

            Spacer()
        }
        .padding(DesignTokens.spacingSection)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignTokens.bgPrimary)
    }

    // MARK: - Helpers

    private func countCategories(_ nodes: [TreeNodeState]) -> Int {
        nodes.count + nodes.flatMap(\.children).reduce(0) { $0 + countCategories([$1]) }
    }

    private func maxTreeDepth(_ nodes: [TreeNodeState]) -> Int {
        guard !nodes.isEmpty else { return 0 }
        return 1 + (nodes.map { maxTreeDepth($0.children) }.max() ?? 0)
    }

    private func findLargest(_ nodes: [TreeNodeState]) -> (String, Int)? {
        var best: (String, Int)?
        for node in nodes {
            let total = totalNotes(node)
            if best == nil || total > best!.1 {
                best = (node.name, total)
            }
        }
        return best
    }

    private func totalNotes(_ node: TreeNodeState) -> Int {
        node.noteCount + node.children.reduce(0) { $0 + totalNotes($1) }
    }
}
