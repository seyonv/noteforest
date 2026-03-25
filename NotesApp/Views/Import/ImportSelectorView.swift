import SwiftUI

struct ImportSelectorView: View {
    @Bindable var viewModel: ImportViewModel
    @Environment(\.modelContext) private var modelContext
    @State private var showFilePicker = false

    var body: some View {
        VStack(spacing: DesignTokens.spacingSection) {
            Spacer()

            // Hero text
            VStack(spacing: DesignTokens.spacingDefault) {
                Text("Watch your messy notes\norganize themselves")
                    .font(DesignTokens.fontCelebration)
                    .foregroundStyle(DesignTokens.textPrimary)
                    .multilineTextAlignment(.center)

                Text("Import your Apple Notes and watch AI create a perfect category tree in real-time.")
                    .font(DesignTokens.fontBody)
                    .foregroundStyle(DesignTokens.textSecondary)
                    .multilineTextAlignment(.center)
            }

            // Import options
            VStack(spacing: DesignTokens.spacingDefault) {
                Button {
                    showFilePicker = true
                } label: {
                    Label("Import from Markdown Files", systemImage: "folder")
                        .frame(maxWidth: 300)
                        .padding(.vertical, DesignTokens.spacingDefault)
                }
                .buttonStyle(.borderedProminent)
                .tint(DesignTokens.accent)

                Text("Export your notes from Apple Notes as Markdown,\nthen select the folder here.")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textTertiary)
                    .multilineTextAlignment(.center)
            }

            // Start fresh option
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
            isPresented: $showFilePicker,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task {
                    await viewModel.importFromDirectory(url, modelContext: modelContext)
                }
            case .failure(let error):
                viewModel.errorMessage = "Could not open folder: \(error.localizedDescription)"
            }
        }
    }
}
