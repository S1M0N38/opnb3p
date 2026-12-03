import SwiftUI

@main
struct Opnb3pApp: App {
    /// Placeholder state until CoreBluetooth lands: the UI edits this model, but
    /// nothing is sent anywhere yet.
    @State private var model = BudsModel(snapshot: .connected)

    var body: some Scene {
        WindowGroup("Nord Buds 3 Pro") {
            ContentView(model: model)
        }
        .defaultSize(width: 680, height: 760)
        .commands {
            // Single-window utility: the app owns one window, so drop "New Window".
            CommandGroup(replacing: .newItem) {}

            CommandMenu("Device") {
                Button(model.ringing ? "Stop Ringing" : "Find My Buds") {
                    model.ringing.toggle()
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
            }
        }
    }
}
