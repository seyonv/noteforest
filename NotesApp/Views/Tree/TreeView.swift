import SwiftUI

struct TreeView: View {
    @Bindable var viewModel: TreeViewModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(viewModel.flattenedNodes, id: \.node.id) { item in
                    TreeNodeView(
                        node: item.node,
                        isLast: item.isLast,
                        parentConnectors: item.parentConnectors,
                        isSelected: viewModel.selectedCategoryID == item.node.id,
                        onTap: { viewModel.selectCategory(item.node.id) },
                        onToggle: { viewModel.toggleExpanded(item.node.id) }
                    )
                }
            }
            .padding(.horizontal, DesignTokens.spacingTight)
            .padding(.vertical, DesignTokens.spacingDefault)
        }
        .background(DesignTokens.bgPrimary)
    }
}
