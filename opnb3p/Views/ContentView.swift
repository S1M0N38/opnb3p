import SwiftUI

/// The app's single window: a settings-style sidebar and one pane at a time.
///
/// Every edit lives in `BudsModel`; no write reaches the buds until the Bluetooth
/// link exists.
struct ContentView: View {
    @Bindable var model: BudsModel
    @State private var pane: BudsModel.Pane? = .overview

    var body: some View {
        NavigationSplitView {
            List(BudsModel.Pane.allCases, selection: $pane) { item in
                Label(item.rawValue, systemImage: item.symbol).tag(item)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 200)
        } detail: {
            detail
                .navigationTitle(pane?.rawValue ?? BudsModel.Pane.overview.rawValue)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        if pane == .gestures {
                            Button {
                                model.addProfile()
                            } label: {
                                Label("New profile", systemImage: "plus")
                            }
                            .help("Create a gesture profile")
                        }
                    }
                }
        }
        .frame(minWidth: 900, minHeight: 620)
    }

    @ViewBuilder private var detail: some View {
        switch pane ?? .overview {
        case .overview: OverviewPane(model: model)
        case .sound: SoundPane(model: model)
        case .connections: ConnectionsPane(model: model)
        case .gestures: GesturesPane(model: model)
        }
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
