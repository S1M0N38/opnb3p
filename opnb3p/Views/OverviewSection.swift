import SwiftUI

/// Case and both buds as one list: one row per object, the name anchoring the row,
/// placement as a quiet inline caption, and the battery on a trailing rail.
///
/// The rows are top-level children of the section, so `Form` owns the separators,
/// the row heights and the alignment. Nothing here measures anything.
struct OverviewSection: View {
    @Bindable var model: BudsModel

    private var buds: BudsSnapshot { model.snapshot }

    var body: some View {
        Section {
            row(
                symbol: "earbuds.case",
                title: "Case",
                state: caseState,
                battery: buds.caseState.battery
            )
            row(
                symbol: "earbuds.in.ear.left",
                title: "Left",
                state: budState(buds.left),
                battery: buds.left.battery,
                profile: $model.leftProfileID,
                side: "Left"
            )
            row(
                symbol: "earbuds.in.ear.right",
                title: "Right",
                state: budState(buds.right),
                battery: buds.right.battery,
                profile: $model.rightProfileID,
                side: "Right"
            )
        } header: {
            Text("Buds and case")
        }

        Section {
            ConnectionSection(model: model)
        } header: {
            Text("Connection")
        }
    }

    private var caseState: String {
        let lid = buds.caseState.lidOpen ? "Lid open" : "Lid shut"
        return buds.caseState.pluggedIn
            ? String(localized: "\(lid) · Docked")
            : String(localized: "\(lid) · Not docked")
    }

    private func budState(_ bud: BudsSnapshot.Bud) -> String {
        bud.charging ? String(localized: "\(bud.placement.rawValue) · Charging") : bud.placement.rawValue
    }

    /// `LabeledContent` puts the title leading and the controls trailing, and the
    /// rail stays flush right whether or not the row carries a profile picker.
    private func row(
        symbol: String,
        title: String,
        state: String,
        battery: Int,
        profile: Binding<GestureProfile.ID>? = nil,
        side: String? = nil
    ) -> some View {
        LabeledContent {
            HStack(spacing: 10) {
                if let profile, let side {
                    Picker("\(side) gesture profile", selection: profile) {
                        ForEach(model.profiles) { profile in
                            Text(profile.name).tag(profile.id)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .accessibilityIdentifier(side == "Left" ? AXID.leftProfile : AXID.rightProfile)
                }
                batteryRail(battery)
            }
        } label: {
            Label {
                HStack(spacing: 6) {
                    Text(title)
                    Text(state)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            } icon: {
                Image(systemName: symbol)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func batteryRail(_ level: Int) -> some View {
        HStack(spacing: 8) {
            ProgressView(value: Double(level), total: 100)
                .progressViewStyle(.linear)
                .tint(level > 20 ? .accentColor : .red)
                .frame(width: 90)
                .accessibilityHidden(true)
            Text("\(level)%")
                .font(.callout.weight(.medium))
                .monospacedDigit()
                .frame(width: 40, alignment: .trailing)
                .accessibilityLabel(String(localized: "Battery \(level) percent"))
        }
    }
}

#Preview {
    Form {
        OverviewSection(model: BudsModel(snapshot: .connected))
    }
    .formStyle(.grouped)
    .frame(width: 680, height: 620)
}
