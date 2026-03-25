import SwiftUI

struct SettingsView: View {
    @State private var apiKey: String = KeychainService.loadAPIKey() ?? ""
    @State private var showKey = false
    @State private var saved = false

    var body: some View {
        Form {
            Section("Claude API Key") {
                HStack {
                    if showKey {
                        TextField("sk-ant-...", text: $apiKey)
                            .textFieldStyle(.plain)
                            .font(.system(.body, design: .monospaced))
                    } else {
                        SecureField("sk-ant-...", text: $apiKey)
                            .textFieldStyle(.plain)
                    }

                    Button(showKey ? "Hide" : "Show") {
                        showKey.toggle()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(DesignTokens.textSecondary)
                }

                Button("Save API Key") {
                    let trimmed = apiKey.trimmingCharacters(in: .whitespaces)
                    guard !trimmed.isEmpty else { return }
                    try? KeychainService.saveAPIKey(trimmed)
                    saved = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        saved = false
                    }
                }
                .disabled(apiKey.trimmingCharacters(in: .whitespaces).isEmpty)

                if saved {
                    Text("Saved!")
                        .foregroundStyle(DesignTokens.success)
                        .font(DesignTokens.fontCaption)
                }
            }

            Section("About") {
                Text("Notes uses the Claude API to categorize your notes. You need your own API key from console.anthropic.com.")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textSecondary)
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 400, minHeight: 200)
    }
}
