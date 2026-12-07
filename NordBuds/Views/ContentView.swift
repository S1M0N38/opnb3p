import SwiftUI

/// The app's single window: everything the buds can be told, on one page.
///
/// Three sections rather than three panes. The whole surface is about two screens
/// tall, and this app is opened to change one thing and closed again — navigation
/// that has to be re-learned on every visit costs more than scrolling saves.
struct ContentView: View {
    @Bindable var model: BudsModel

    var body: some View {
        VStack(spacing: 0) {
            LinkBanner(model: model)

            Form {
                OverviewSection(model: model)
                SoundSection(model: model)
                GesturesSection(model: model)
            }
            .formStyle(.grouped)
            .disabled(!model.isLive)
        }
        .frame(minWidth: 600, minHeight: 560)
        .task {
            // The audit lane asks for a rendered form, not a radio: `--fixture` keeps the sample state
            // enabled so the accessibility checks do not depend on whether the buds happen to be awake.
            guard !ProcessInfo.processInfo.arguments.contains("--fixture") else { return }
            model.start()
        }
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
        .help(model.ringing ? String(localized: "Stop ringing") : String(localized: "Find my buds"))
        .disabled(!model.isLive)
        .accessibilityLabel(model.ringing ? String(localized: "Stop ringing") : String(localized: "Find my buds"))
        .accessibilityIdentifier(AXID.findMyBuds)
    }
}

#Preview("Connected") {
    ContentView(model: BudsModel(snapshot: .connected))
        .frame(width: 680, height: 760)
}

#Preview("Asleep in case") {
    ContentView(model: BudsModel(
        snapshot: .asleepInCase,
        link: .notFound,
        lastSeen: .now.addingTimeInterval(-3 * 3600)
    ))
    .frame(width: 680, height: 760)
}

#Preview("Phone has the buds") {
    // Not a failure: the phone holds a link, the buds are still readable, so this is `ready`
    // with the phone's row showing the connection.
    ContentView(model: BudsModel(
        snapshot: .phoneHasBuds,
        link: .ready,
        lastSeen: .now.addingTimeInterval(-60)
    ))
    .frame(width: 680, height: 760)
}

#Preview("Permission needed") {
    ContentView(model: BudsModel(snapshot: .bluetoothDenied, link: .permissionDenied))
        .frame(width: 680, height: 760)
}
