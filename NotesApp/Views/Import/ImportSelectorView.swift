import SwiftUI
import UniformTypeIdentifiers

struct ImportSelectorView: View {
    @Bindable var viewModel: ImportViewModel
    @Environment(\.modelContext) private var modelContext
    @State private var showPicker = false

    var body: some View {
        VStack(spacing: DesignTokens.spacingSection) {
            Spacer()

            VStack(spacing: DesignTokens.spacingDefault) {
                Text("Watch your messy notes\norganize themselves")
                    .font(DesignTokens.fontCelebration)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Import your Apple Notes and watch them get organized in real-time.")
                    .font(DesignTokens.fontBody)
                    .foregroundStyle(DesignTokens.textSecondary)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: DesignTokens.spacingDefault) {
                Button {
                    showPicker = true
                } label: {
                    Label("Import Notes", systemImage: "square.and.arrow.down")
                        .frame(maxWidth: 300)
                        .padding(.vertical, DesignTokens.spacingDefault)
                }
                .buttonStyle(.borderedProminent)
                .tint(DesignTokens.accent)

                Text("Select a folder of Markdown files, or pick individual .md files.")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textTertiary)
                    .multilineTextAlignment(.center)
            }

            Button("Start fresh — just take notes") {
                viewModel.skipToBrowsing()
            }
            .buttonStyle(.plain)
            .foregroundStyle(DesignTokens.textSecondary)
            .font(DesignTokens.fontCaption)

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.error)
                    .padding()
                    .background(DesignTokens.error.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusCard))
            }

            Spacer()
        }
        .padding(DesignTokens.spacingSection)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DesignTokens.bgPrimary)
        .fileImporter(
            isPresented: $showPicker,
            allowedContentTypes: [.folder, UTType(filenameExtension: "md") ?? .plainText, .plainText],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                guard !urls.isEmpty else { return }
                Task {
                    await viewModel.importURLs(urls, modelContext: modelContext)
                }
            case .failure(let error):
                viewModel.errorMessage = "Could not open: \(error.localizedDescription)"
            }
        }
    }
}
