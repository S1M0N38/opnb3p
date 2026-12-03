import AppKit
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

            CommandGroup(replacing: .appInfo) {
                Button("About Nord Buds 3 Pro") { showAbout() }
            }

            CommandMenu("Device") {
                Button(model.ringing ? "Stop Ringing" : "Find My Buds") {
                    model.ringing.toggle()
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .disabled(!model.isLive)
            }
        }
    }

    /// The standard panel with a credit line that names the device instead of the
    /// repo: product id and the firmware every value in the app was measured on.
    private func showAbout() {
        NSApplication.shared.orderFrontStandardAboutPanel(options: [
            .applicationName: "Nord Buds 3 Pro",
            .credits: NSAttributedString(
                string: String(localized: "An unofficial configurator for the OnePlus Nord Buds 3 Pro.\nProduct \(BudsSnapshot.product) · firmware \(model.snapshot.firmware)"),
                attributes: [.font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)]
            ),
        ])
    }
}
