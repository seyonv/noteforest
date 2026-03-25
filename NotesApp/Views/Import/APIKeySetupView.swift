import SwiftUI

struct APIKeySetupView: View {
    @Bindable var viewModel: ImportViewModel
    @State private var showKey = false

    var body: some View {
        VStack(spacing: DesignTokens.spacingSection) {
            Spacer()

            VStack(spacing: DesignTokens.spacingDefault) {
                Text("Welcome to Notes")
                    .font(DesignTokens.fontCelebration)
                    .foregroundStyle(DesignTokens.textPrimary)

                Text("Enter your Claude API key to get started.\nGet one at console.anthropic.com")
                    .font(DesignTokens.fontBody)
                    .foregroundStyle(DesignTokens.textSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: DesignTokens.spacingDefault) {
                HStack {
                    if showKey {
                        TextField("sk-ant-...", text: $viewModel.apiKey)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.body, design: .monospaced))
                    } else {
                        SecureField("sk-ant-...", text: $viewModel.apiKey)
                            .textFieldStyle(.roundedBorder)
                    }

                    Button(showKey ? "Hide" : "Show") {
                        showKey.toggle()
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(DesignTokens.textSecondary)
                }
                .frame(maxWidth: 400)

                Button("Continue") {
                    viewModel.saveAPIKey()
                }
                .buttonStyle(.borderedProminent)
                .tint(DesignTokens.accent)
                .disabled(viewModel.apiKey.trimmingCharacters(in: .whitespaces).isEmpty)

                if let error = viewModel.errorMessage {
                    Text(error)
                        .font(DesignTokens.fontCaption)
                        .foregroundStyle(DesignTokens.error)
                }
            }

            Spacer()
        }
        .padding(DesignTokens.spacingSection)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignTokens.bgPrimary)
    }
}
