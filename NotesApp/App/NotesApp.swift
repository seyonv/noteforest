import SwiftUI
import SwiftData

@main
struct NotesApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [CategoryNode.self, NoteEntry.self])

        #if os(macOS)
        Settings {
            SettingsView()
        }
        #endif
    }
}
