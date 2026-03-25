import SwiftUI

enum DesignTokens {
    // MARK: - Colors (Warm Neutral "Paper" palette)

    static let bgPrimary = Color(hex: 0xFAFAF8)
    static let bgSecondary = Color(hex: 0xF2F1ED)
    static let bgHover = Color(hex: 0xECEAE4)
    static let textPrimary = Color(hex: 0x1A1A1A)
    static let textSecondary = Color(hex: 0x6B6B60)
    static let textTertiary = Color(hex: 0x8C8C80)
    static let accent = Color(hex: 0xD4A853)
    static let accentSubtle = Color(hex: 0xD4A853).opacity(0.12)
    static let border = Color(hex: 0xE5E3DD)
    static let treeConnector = Color(hex: 0xD4D2CC)
    static let error = Color(hex: 0xDC2626)
    static let success = Color(hex: 0x16A34A)

    // MARK: - Typography

    static let fontBody = Font.system(size: 14)
    static let fontCaption = Font.system(size: 12)
    static let fontPreview = Font.system(size: 13)
    static let fontNoteTitle = Font.system(size: 15, weight: .semibold)
    static let fontSectionHeader = Font.system(size: 20, weight: .semibold)
    static let fontCelebration = Font.system(size: 28, weight: .semibold)
    static let fontTreeNode = Font.system(size: 14, weight: .medium)
    static let fontBadge = Font.system(size: 12, weight: .medium)

    // MARK: - Spacing

    static let spacingTight: CGFloat = 8
    static let spacingDefault: CGFloat = 12
    static let spacingComfortable: CGFloat = 16
    static let spacingSection: CGFloat = 24

    // MARK: - Radius

    static let radiusBadge: CGFloat = 4
    static let radiusCard: CGFloat = 6
    static let radiusModal: CGFloat = 12

    // MARK: - Tree

    static let treeIndent: CGFloat = 16
    static let treeConnectorWidth: CGFloat = 1

    // MARK: - Layout

    static let sidebarWidth: CGFloat = 240
}

extension Color {
    init(hex: UInt, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}
