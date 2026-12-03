import SwiftUI

/// The app's single window: everything the buds can be told, on one page.
///
/// Three sections rather than three panes. The whole surface is about two screens
/// tall, and this app is opened to change one thing and closed again — navigation
/// that has to be re-learned on every visit costs more than scrolling saves.
struct ContentView: View {
    @Bindable var model: BudsModel

    var body: some View {
        Form {
            OverviewSection(model: model)
            SoundSection(model: model)
            GesturesSection(model: model)
        }
        .formStyle(.grouped)
        .frame(minWidth: 600, minHeight: 560)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                findMyBudsButton
            }
        }
    }

    /// Idle a bell; while the buds ring the same item turns red. No label: the
    /// hover text names the action.
    private var findMyBudsButton: some View {
        Button {
            model.ringing.toggle()
        } label: {
            Image(systemName: model.ringing ? "bell.slash" : "bell")
                .foregroundStyle(model.ringing ? Color.red : Color.primary)
        }
        .help(model.ringing ? "Stop ringing" : "Find my buds")
        .accessibilityLabel(model.ringing ? "Stop ringing" : "Find my buds")
        .accessibilityIdentifier(AXID.findMyBuds)
    }
}

#Preview("Connected") {
    ContentView(model: BudsModel(snapshot: .connected))
        .frame(width: 680, height: 760)
}

#Preview("Lid shut") {
    ContentView(model: BudsModel(snapshot: .asleepInCase))
        .frame(width: 680, height: 760)
}
