import SwiftUI

/// Overview → Connection: the dual-connection switch, the linked hosts, and the
/// only supported add flow (the case-button pairing steps).
///
/// The switch is the master row; the host rows follow A Gen2's placement with
/// D Gen2's MAC under the name. A host's row is its action surface: Disconnect
/// frees the link, Forget Device… deletes the buds' record after a confirmation.
struct ConnectionSection: View {
    @Bindable var model: BudsModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hostToForget: BudsSnapshot.Host?
    @State private var showingAddDevice = false

    private var hosts: [BudsSnapshot.Host] { model.connectedHosts }

    private let linksMax = 2
    private let iconColumn: CGFloat = 24
    private let statusWidth: CGFloat = 80
    private let controlColumn: CGFloat = 34
    /// The card's 52 pt divider inset is 36 pt inside the form's 16 pt row inset.
    private let dividerInset: CGFloat = 36

    var body: some View {
        VStack(spacing: 0) {
            switchRow

            if model.dualConnect {
                Divider()
                    .padding(.leading, dividerInset)

                ForEach(Array(hosts.enumerated()), id: \.element.id) { index, host in
                    hostRow(host)
                    if index < hosts.count - 1 {
                        Divider()
                            .padding(.leading, dividerInset)
                    }
                }

                if hosts.count < linksMax {
                    Divider()
                        .padding(.leading, dividerInset)
                    addRow
                }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: model.dualConnect)
        .sheet(isPresented: $showingAddDevice) {
            PairDeviceSheet()
        }
        .confirmationDialog(
            "Forget “\(hostToForget?.name ?? "this device")”?",
            isPresented: Binding(
                get: { hostToForget != nil },
                set: { if !$0 { hostToForget = nil } }
            ),
            presenting: hostToForget
        ) { host in
            Button("Forget Device", role: .destructive) {
                model.forget(host)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This deletes the pairing from the buds.")
        }
    }

    private var switchRow: some View {
        HStack(spacing: 12) {
            Text("Dual connection")
                .font(.body.weight(.medium))

            Spacer(minLength: 12)

            if model.dualConnect {
                value("\(hosts.count) of \(linksMax) links")
            }

            Toggle("Dual connection", isOn: $model.dualConnect)
                .labelsHidden()
                .toggleStyle(.switch)
                .frame(width: controlColumn, height: 22, alignment: .trailing)
        }
        .padding(.vertical, 12)
    }

    private func hostRow(_ host: BudsSnapshot.Host) -> some View {
        HStack(spacing: 12) {
            Image(systemName: host.symbol)
                .font(.system(size: 19))
                .foregroundStyle(.secondary)
                .frame(width: iconColumn)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(host.name)
                        .font(.body)
                        .lineLimit(1)

                    if host.thisDevice {
                        thisMacBadge
                    }

                    if host.playing {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(Color.accentColor)
                            .accessibilityLabel("Playing")
                    }
                }
                .frame(height: 17)

                Text(host.mac)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            value("Connected")

            Menu {
                Button("Disconnect") {
                    model.disconnect(host)
                }
                Button("Forget Device…", role: .destructive) {
                    hostToForget = host
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: controlColumn, height: 24, alignment: .trailing)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Actions for \(host.name)")
        }
        .padding(.vertical, 12)
    }

    /// Right-aligned in the shared 80 pt value column; a longer status grows
    /// left instead of clipping. The count and every "Connected" share an edge.
    private func value(_ text: String) -> some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .monospacedDigit()
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .frame(minWidth: statusWidth, alignment: .trailing)
    }

    private var thisMacBadge: some View {
        Text("This Mac")
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))
    }

    private var addRow: some View {
        Button {
            showingAddDevice = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.tint)
                    .frame(width: iconColumn)

                Text("Add device…")
                    .foregroundStyle(.tint)

                Spacer()
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Add device")
    }
}

#Preview {
    ConnectionSection(model: BudsModel(snapshot: .connected))
        .frame(width: 700, height: 360)
}
