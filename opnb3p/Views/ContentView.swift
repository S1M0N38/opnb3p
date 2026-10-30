import SwiftUI

/// The app's single window: a settings-style sidebar and one pane at a time.
///
/// Every edit lives in `BudsModel`; no write reaches the buds until the Bluetooth
/// link exists.
struct ContentView: View {
    @Bindable var model: BudsModel
    @State private var pane: BudsModel.Pane?

    init(model: BudsModel, startPane: BudsModel.Pane = .overview) {
        self.model = model
        _pane = State(initialValue: startPane)
    }

    var body: some View {
        NavigationSplitView {
            List(BudsModel.Pane.allCases, selection: $pane) { item in
                Label(item.rawValue, systemImage: item.symbol)
                    .tag(item)
                    .accessibilityIdentifier(AXID.sidebarRow(item))
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 200)
        } detail: {
            detail
        }
        .navigationTitle(pane?.rawValue ?? BudsModel.Pane.overview.rawValue)
        .toolbar {
            if pane == .overview {
                ToolbarItem(placement: .primaryAction) {
                    findMyBudsButton
                }
            }
            if pane == .gestures {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        model.addProfile()
                    } label: {
                        Label("New profile", systemImage: "plus")
                    }
                    .help("Create a gesture profile")
                    .accessibilityIdentifier(AXID.addProfile)
                }
            }
        }
        .frame(minWidth: 900, minHeight: 620)
    }

    @ViewBuilder private var detail: some View {
        switch pane ?? .overview {
        case .overview: OverviewPane(model: model)
        case .sound: SoundPane(model: model)
        case .gestures: GesturesPane(model: model)
        }
    }

    /// Idle a bell; while the buds ring the same item turns red. No label: the
    /// hover text names the action, as the `+` on Gestures does.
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
        .frame(width: 1000, height: 700)
}

#Preview("Lid shut") {
    ContentView(model: BudsModel(snapshot: .asleepInCase))
        .frame(width: 1000, height: 700)
}
