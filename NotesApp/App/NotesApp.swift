import SwiftUI
import SwiftData

@main
struct NotesApp: App {
    @FocusedBinding(\.showCommandPalette) var showCommandPalette

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [CategoryNode.self, NoteEntry.self])
        .commands {
            CommandGroup(after: .textEditing) {
                Button("Command Palette") {
                    showCommandPalette?.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)
            }
        }

        #if os(macOS)
        Settings {
            SettingsView()
        }
        #endif
    }
}

// Focused value for command palette toggle
struct ShowCommandPaletteKey: FocusedValueKey {
    typealias Value = Binding<Bool>
}

extension FocusedValues {
    var showCommandPalette: Binding<Bool>? {
        get { self[ShowCommandPaletteKey.self] }
        set { self[ShowCommandPaletteKey.self] = newValue }
    }
}
