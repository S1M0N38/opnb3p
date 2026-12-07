import SwiftUI

/// Overview → Connection: the dual-connection switch, the paired hosts, and the
/// only supported add flow (the case-button pairing steps).
///
/// Rows are `LabeledContent` like every other section, so the icons, the value
/// column and the separators are the Form's, not a set of hand-tuned widths.
/// A host's row is its action surface, and it offers one action: Disconnect, which sends `040B` and
/// makes the host drop. "Forget Device" is what the phone app shows — this firmware has no
/// implementation for it, so the app does not pretend to offer one. There is no Connect action either:
/// `040B` would need a link to act on, and a host must initiate its own.
struct ConnectionSection: View {
    @Bindable var model: BudsModel

    @State private var showingAddDevice = false

    private let linksMax = 2

    var body: some View {
        Group {
            Toggle("Dual connection", isOn: $model.dualConnect)
                .toggleStyle(.switch)
                .accessibilityIdentifier(AXID.dualConnection)

            if model.dualConnect {
                ForEach(Array(model.hosts.enumerated()), id: \.element.id) { index, host in
                    hostRow(host, index: index)
                }

                // A link slot is free when fewer hosts are connected, not when
                // fewer are paired: the buds remember more pairings than links.
                if model.connectedHosts.count < linksMax {
                    addRow
                }
            }
        }
        .sheet(isPresented: $showingAddDevice) {
            PairDeviceSheet()
        }
    }

    private func hostRow(_ host: BudsSnapshot.Host, index: Int) -> some View {
        LabeledContent {
            HStack(spacing: 10) {
                Text(host.isConnected ? String(localized: "Connected") : String(localized: "Not connected"))
                    .foregroundStyle(.secondary)
                actions(host, index: index)
            }
        } label: {
            HStack(spacing: 6) {
                Text(host.name)
                if host.thisDevice {
                    Text("This Mac")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if host.playing {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.caption2)
                        .foregroundStyle(.tint)
                        .accessibilityLabel("Playing")
                }
            }
        }
    }

    /// Disconnect only. "Forget Device" is the action the phone app shows and this firmware does not
    /// implement — `040B` action 2 is accepted and then ignored — so the app does not offer it.
    private func actions(_ host: BudsSnapshot.Host, index: Int) -> some View {
        Menu {
            Button("Disconnect") {
                Task { await model.disconnect(host) }
            }
            .disabled(!host.isConnected)
        } label: {
            Image(systemName: "ellipsis")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Actions for \(host.name)")
        .accessibilityIdentifier(AXID.hostMenu(index))
    }

    private var addRow: some View {
        Button {
            showingAddDevice = true
        } label: {
            Label("Add device…", systemImage: "plus.circle.fill")
        }
        .accessibilityLabel("Add device")
        .accessibilityIdentifier(AXID.addDevice)
    }
}

#Preview {
    Form {
        Section {
            ConnectionSection(model: BudsModel(snapshot: .connected))
        } header: {
            Text("Connection")
        }
    }
    .formStyle(.grouped)
    .frame(width: 680, height: 300)
}
