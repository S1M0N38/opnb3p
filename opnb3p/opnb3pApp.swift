import SwiftUI

@main
struct Opnb3pApp: App {
    /// Placeholder state until CoreBluetooth lands: the UI edits this model, but
    /// nothing is sent anywhere yet.
    @State private var model = BudsModel(snapshot: .connected)

    var body: some Scene {
        WindowGroup("opnb3p") {
            ContentView(model: model)
        }
        .defaultSize(width: 1120, height: 740)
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
