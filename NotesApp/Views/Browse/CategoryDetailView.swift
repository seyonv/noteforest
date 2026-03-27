import SwiftUI

enum CategoryViewMode: String, CaseIterable {
    case organized = "Organized"
    case original = "Original"
}

struct CategoryDetailView: View {
    let categoryName: String
    let notes: [NoteEntry]
    @Binding var selectedNoteID: UUID?
    @State private var viewMode: CategoryViewMode = .organized
    @State private var synthesized: SynthesizedView?

    var body: some View {
        VStack(spacing: 0) {
            // View mode toggle
            header

            Divider()

            // Content based on mode
            switch viewMode {
            case .organized:
                organizedView
            case .original:
                NoteListView(notes: notes, selectedNoteID: $selectedNoteID)
            }
        }
        .background(DesignTokens.bgPrimary)
        .onAppear { synthesizeNotes() }
        .onChange(of: notes.count) { synthesizeNotes() }
    }

    // MARK: - Header with toggle

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(categoryName)
                    .font(DesignTokens.fontSectionHeader)
                    .foregroundStyle(DesignTokens.textPrimary)

                Text("\(notes.count) note\(notes.count == 1 ? "" : "s")")
                    .font(DesignTokens.fontCaption)
                    .foregroundStyle(DesignTokens.textTertiary)
            }

            Spacer()

            // Toggle
            Picker("View", selection: $viewMode) {
                ForEach(CategoryViewMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 200)
        }
        .padding(.horizontal, DesignTokens.spacingComfortable)
        .padding(.vertical, DesignTokens.spacingDefault)
        .background(DesignTokens.bgSecondary.opacity(0.5))
    }

    // MARK: - Organized (synthesized) view

    private var organizedView: some View {
        ScrollView {
            if let synthesized {
                VStack(alignment: .leading, spacing: DesignTokens.spacingComfortable) {
                    // Summary badge
                    Text(synthesized.summary)
                        .font(DesignTokens.fontCaption)
                        .foregroundStyle(DesignTokens.textTertiary)
                        .padding(.horizontal, DesignTokens.spacingDefault)
                        .padding(.vertical, 4)
                        .background(DesignTokens.bgSecondary)
                        .clipShape(Capsule())

                    // Sections
                    ForEach(synthesized.sections) { section in
                        SynthesizedSectionView(section: section)
                    }
                }
                .padding(DesignTokens.spacingComfortable)
            } else {
                ProgressView()
                    .padding()
            }
        }
    }

    // MARK: - Synthesize

    private func synthesizeNotes() {
        let synthesizer = NoteSynthesizer()
        let noteData = notes.map { NoteEntryData(title: $0.title, body: $0.body) }
        synthesized = synthesizer.synthesize(categoryName: categoryName, notes: noteData)
    }
}

struct SynthesizedSectionView: View {
    let section: SynthesizedSection

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingTight) {
            // Section heading
            Text(section.heading)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(DesignTokens.textPrimary)

            // Bullets
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(section.bullets.enumerated()), id: \.offset) { _, bullet in
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(DesignTokens.accent)
                            .frame(width: 5, height: 5)
                            .padding(.top, 6)

                        Text(bullet)
                            .font(DesignTokens.fontBody)
                            .foregroundStyle(DesignTokens.textPrimary)
                            .textSelection(.enabled)
                    }
                }
            }
        }
        .padding(DesignTokens.spacingDefault)
        .background(DesignTokens.bgSecondary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusCard))
    }
}
