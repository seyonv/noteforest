import SwiftUI

struct TreeNodeView: View {
    let node: TreeNodeState
    let isLast: Bool
    let parentConnectors: [Bool]
    let isSelected: Bool
    let onTap: () -> Void
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            // Connector lines
            connectorLines

            // Chevron
            chevron

            // Category name
            Text(node.name)
                .font(DesignTokens.fontTreeNode)
                .foregroundStyle(isSelected ? DesignTokens.textPrimary : DesignTokens.textPrimary)
                .lineLimit(1)

            Spacer()

            // Note count badge
            if node.noteCount > 0 {
                Text("\(node.noteCount)")
                    .font(DesignTokens.fontBadge)
                    .foregroundStyle(DesignTokens.textTertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(DesignTokens.bgSecondary)
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 4)
        .padding(.trailing, DesignTokens.spacingTight)
        .background(
            RoundedRectangle(cornerRadius: DesignTokens.radiusBadge)
                .fill(isSelected ? DesignTokens.accentSubtle : Color.clear)
        )
        .background(
            // Glow effect for newly updated nodes
            RoundedRectangle(cornerRadius: DesignTokens.radiusBadge)
                .fill(DesignTokens.accent.opacity(node.isNew ? 0.08 : 0))
        )
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
        .transition(.asymmetric(
            insertion: .move(edge: .leading).combined(with: .opacity),
            removal: .opacity
        ))
    }

    // MARK: - Subviews

    private var connectorLines: some View {
        HStack(spacing: 0) {
            ForEach(Array(parentConnectors.enumerated()), id: \.offset) { _, showLine in
                Rectangle()
                    .fill(showLine ? DesignTokens.treeConnector : Color.clear)
                    .frame(width: DesignTokens.treeConnectorWidth)
                    .frame(width: DesignTokens.treeIndent)
            }

            // Current level connector
            if node.depth > 0 || !parentConnectors.isEmpty {
                HStack(spacing: 0) {
                    // Vertical line (half height if last)
                    VStack(spacing: 0) {
                        Rectangle()
                            .fill(DesignTokens.treeConnector)
                            .frame(width: DesignTokens.treeConnectorWidth)
                        if isLast {
                            Color.clear
                        } else {
                            Rectangle()
                                .fill(DesignTokens.treeConnector)
                                .frame(width: DesignTokens.treeConnectorWidth)
                        }
                    }
                    .frame(width: DesignTokens.treeConnectorWidth)

                    // Horizontal line to node
                    Rectangle()
                        .fill(DesignTokens.treeConnector)
                        .frame(height: DesignTokens.treeConnectorWidth)
                        .frame(width: 8)
                }
                .frame(width: DesignTokens.treeIndent)
            }
        }
    }

    private var chevron: some View {
        Group {
            if !node.children.isEmpty {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(DesignTokens.textTertiary)
                    .rotationEffect(.degrees(node.isExpanded ? 90 : 0))
                    .frame(width: 16, height: 16)
                    .contentShape(Rectangle())
                    .onTapGesture { onToggle() }
            } else {
                Color.clear.frame(width: 16, height: 16)
            }
        }
        .padding(.trailing, 4)
    }
}
