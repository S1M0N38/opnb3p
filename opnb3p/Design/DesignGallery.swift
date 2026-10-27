import SwiftUI

/// Round 1 review window: pick a shell on the left, pick a device state on the
/// bottom rail. Every variant draws the same `BudsSnapshot`, so a difference you
/// see is a difference in the shell.
///
/// Temporary scaffolding for the design loop. When a direction wins, delete this
/// file, delete `Round1.swift`, and point `WindowGroup` back at `ContentView`.
struct DesignGallery: View {
    @State private var variant: Variant? = .round2
    @State private var state: StateChoice = .connected

    enum Variant: String, CaseIterable, Identifiable {
        case round2 = "R2 · Chosen shell"
        case sidebar = "1 · Sidebar"
        case dashboard = "2 · Dashboard"
        case tabs = "3 · Tabs"
        case inspector = "4 · Inspector"
        case compact = "5 · Compact"
        case profiles = "6 · Profiles"
        case spatial = "7 · Spatial"
        case tiles = "8 · Tiles"

        var id: String { rawValue }

        var bet: String {
            switch self {
            case .round2: "Sidebar, dials, profiles as the object"
            case .sidebar: "Settings shape: map left, one pane right"
            case .dashboard: "No navigation, seven cards stacked"
            case .tabs: "One narrow column, segmented top"
            case .inspector: "Status in the titlebar, dense list"
            case .compact: "340 pt panel: the daily three"
            case .profiles: "The profile is the document"
            case .spatial: "Buds drawn at size, gestures attached"
            case .tiles: "Home screen of tiles, not a list"
            }
        }
    }

    enum StateChoice: String, CaseIterable, Identifiable {
        case connected = "Connected"
        case phoneHasBuds = "Phone has the buds"
        case asleepInCase = "Asleep in case"
        case permissionDenied = "Permission needed"

        var id: String { rawValue }

        var snapshot: BudsSnapshot {
            switch self {
            case .connected: .connected
            case .phoneHasBuds: .phoneHasBuds
            case .asleepInCase: .asleepInCase
            case .permissionDenied: .bluetoothDenied
            }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            rail
            Divider()
            canvas
        }
        .frame(minWidth: 900, minHeight: 620)
    }

    private var rail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Round 1 · the shell")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .padding(.bottom, 6)

            List(Variant.allCases, selection: $variant) { item in
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.rawValue).font(.callout)
                    Text(item.bet)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                .tag(item)
                .padding(.vertical, 2)
            }
            .listStyle(.sidebar)

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("Device state")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Picker("", selection: $state) {
                    ForEach(StateChoice.allCases) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
        }
        .frame(width: 220)
        .background(.background.secondary)
    }

    @ViewBuilder private var canvas: some View {
        switch variant ?? .round2 {
        case .round2: R2Shell(buds: state.snapshot)
        case .sidebar: R1Sidebar(buds: state.snapshot)
        case .dashboard: R1Dashboard(buds: state.snapshot)
        case .tabs: R1Tabs(buds: state.snapshot)
        case .inspector: R1Inspector(buds: state.snapshot)
        case .compact: R1Compact(buds: state.snapshot)
        case .profiles: R1Profiles(buds: state.snapshot)
        case .spatial: R1Spatial(buds: state.snapshot)
        case .tiles: R1Tiles(buds: state.snapshot)
        }
    }
}

#Preview {
    DesignGallery()
        .frame(width: 1100, height: 720)
}
