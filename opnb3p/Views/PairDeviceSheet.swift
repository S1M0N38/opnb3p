import SwiftUI

/// Adding a host is a physical pairing flow on the buds; the app only explains
/// the steps. There is no scan, picker, or pairing command on this firmware.
struct PairDeviceSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Add a device")
                .font(.title2.weight(.semibold))

            VStack(alignment: .leading, spacing: 14) {
                step(1, "Put both buds in the case and open the lid.")
                step(2, "Hold the case button for about two seconds.")
                step(3, "Pair with the buds from the new device's Bluetooth settings.")
            }

            HStack {
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 400)
    }

    private func step(_ number: Int, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)")
                .font(.callout.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 16, alignment: .trailing)

            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    PairDeviceSheet()
}
