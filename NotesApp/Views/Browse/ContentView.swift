import SwiftUI

struct ContentView: View {
    var body: some View {
        Text("Notes App")
            .font(DesignTokens.fontSectionHeader)
            .foregroundStyle(DesignTokens.textPrimary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DesignTokens.bgPrimary)
    }
}
