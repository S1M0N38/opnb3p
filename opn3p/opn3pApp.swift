import SwiftUI

@main
struct Opn3pApp: App {
    var body: some Scene {
        WindowGroup("opn3p") {
            ContentView()
        }
        .commands {
            // Single-window utility: the app owns one window, so drop "New Window".
            CommandGroup(replacing: .newItem) {}
        }
    }
}
