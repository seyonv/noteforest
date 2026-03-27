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
            header
            Divider()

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

    // MARK: - Header

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(categoryName)
                    .font(DesignTokens.fontSectionHeader)
                    .foregroundStyle(DesignTokens.textPrimary)

                if let synthesized {
                    Text(synthesized.summary)
                        .font(DesignTokens.fontCaption)
                        .foregroundStyle(DesignTokens.textTertiary)
                }
            }

            Spacer()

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

    // MARK: - Organized view with sections + sub-sections

    private var organizedView: some View {
        ScrollView {
            if let synthesized {
                LazyVStack(alignment: .leading, spacing: DesignTokens.spacingSection) {
                    ForEach(synthesized.sections) { section in
                        SectionView(section: section)
                    }
                }
                .padding(DesignTokens.spacingComfortable)
            } else {
                ProgressView().padding()
            }
        }
    }

    private func synthesizeNotes() {
        let synthesizer = NoteSynthesizer()
        let noteData = notes.map { NoteEntryData(title: $0.title, body: $0.body) }
        synthesized = synthesizer.synthesize(categoryName: categoryName, notes: noteData)
    }
}

// MARK: - Section view (H2 level)

struct SectionView: View {
    let section: SynthesizedSection

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingDefault) {
            // Section header
            Text(section.heading)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(DesignTokens.textPrimary)

            // Sub-sections (H3 level)
            ForEach(section.subSections) { sub in
                SubSectionView(subSection: sub)
            }

            // Ungrouped bullets
            if !section.ungroupedBullets.isEmpty {
                BulletListView(bullets: section.ungroupedBullets)
            }
        }
        .padding(DesignTokens.spacingComfortable)
        .background(DesignTokens.bgSecondary.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.radiusCard))
    }
}

// MARK: - Sub-section view (H3 level)

struct SubSectionView: View {
    let subSection: SynthesizedSubSection

    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingTight) {
            // Sub-heading with accent left border
            HStack(spacing: DesignTokens.spacingTight) {
                RoundedRectangle(cornerRadius: 1)
                    .fill(DesignTokens.accent)
                    .frame(width: 3)

                Text(subSection.heading)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(DesignTokens.accent)
            }
            .frame(height: 20)

            BulletListView(bullets: subSection.bullets)
        }
        .padding(.leading, DesignTokens.spacingTight)
    }
}

// MARK: - Bullet list with markdown-aware rendering

struct BulletListView: View {
    let bullets: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(bullets.enumerated()), id: \.offset) { _, bullet in
                HStack(alignment: .top, spacing: 8) {
                    Circle()
                        .fill(DesignTokens.treeConnector)
                        .frame(width: 4, height: 4)
                        .padding(.top, 7)

                    // Render with bold markdown support
                    renderMarkdownText(bullet)
                        .textSelection(.enabled)
                }
            }
        }
    }

    @ViewBuilder
    private func renderMarkdownText(_ text: String) -> some View {
        if let attributed = try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)) {
            Text(attributed)
                .font(DesignTokens.fontBody)
                .foregroundStyle(DesignTokens.textPrimary)
        } else {
            Text(text)
                .font(DesignTokens.fontBody)
                .foregroundStyle(DesignTokens.textPrimary)
        }
    }
}
