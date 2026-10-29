import SwiftUI

/// Link state, firmware, and the two devices audio can follow.
struct ConnectionsPane: View {
    @Bindable var model: BudsModel

    private var buds: BudsSnapshot { model.snapshot }

    var body: some View {
        Form {
            Section {
                LabeledContent("Buds", value: buds.link.title)
                LabeledContent("Firmware", value: buds.firmware)
                LabeledContent("Last seen", value: buds.lastSeen)
            } header: {
                Text("Status")
            }

            Section {
                Toggle("Connect to two devices at once", isOn: $model.dualConnect)
                    .toggleStyle(.switch)
                if model.dualConnect {
                    ForEach(buds.hosts) { host in
                        LabeledContent(host.name, value: host.isActive ? "Playing" : "Standby")
                    }
                    Button("Add a device…") {}
                }
            } header: {
                Text("Dual connection")
            } footer: {
                Text("Audio follows one device at a time. The other one stays connected for calls.")
            }
        }
        .formStyle(.grouped)
    }
}

#Preview {
    ConnectionsPane(model: BudsModel(snapshot: .connected))
        .frame(width: 800, height: 460)
}
