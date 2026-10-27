import SwiftUI

@main
struct Opnb3pApp: App {
    var body: some Scene {
        WindowGroup("opnb3p") {
            ContentView()
        }
        .defaultSize(width: 480, height: 320)
        .commands {
            // Single-window utility: the app owns one window, so drop "New Window".
            CommandGroup(replacing: .newItem) {}
        }
    }
}
