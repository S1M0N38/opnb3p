import SwiftUI

@main
struct Opnb3pApp: App {
    var body: some Scene {
        WindowGroup("opnb3p") {
            // Design loop scaffolding: swaps the hello-world root for the round-1
            // review window. Revert to ContentView() when a direction is chosen.
            DesignGallery()
        }
        .defaultSize(width: 1120, height: 740)
        .commands {
            // Single-window utility: the app owns one window, so drop "New Window".
            CommandGroup(replacing: .newItem) {}
        }
    }
}
