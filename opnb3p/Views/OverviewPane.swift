import SwiftUI

/// Case and both buds as one grouped list: one row per object, the name anchoring
/// the row, placement as a quiet inline caption, and the battery on a trailing rail
/// — bar first, then the right-aligned number it stands for.
///
/// The gesture profile keeps its own fixed column so both buds' pop-ups and the
/// three battery rails line up; the case row reserves the same column empty rather
/// than letting its bar drift left.
struct OverviewPane: View {
    @Bindable var model: BudsModel

    private var buds: BudsSnapshot { model.snapshot }

    private enum Metric {
        static let icon: CGFloat = 24
        static let iconGap: CGFloat = 12
        static let popup: CGFloat = 116
        static let popupGap: CGFloat = 16
        static let barWidth: CGFloat = 96
        static let barHeight: CGFloat = 6
        static let percent: CGFloat = 44
        static let rowPadding: CGFloat = 12
    }

    var body: some View {
        Form {
            Section {
                VStack(spacing: 0) {
                    row(
                        symbol: "earbuds.case",
                        title: "Case",
                        state: caseState,
                        battery: buds.caseState.battery
                    )
                    divider
                    row(
                        symbol: "earbuds.in.ear.left",
                        title: "Left",
                        state: budState(buds.left),
                        battery: buds.left.battery,
                        profile: $model.leftProfileID,
                        side: "left"
                    )
                    divider
                    row(
                        symbol: "earbuds.in.ear.right",
                        title: "Right",
                        state: budState(buds.right),
                        battery: buds.right.battery,
                        profile: $model.rightProfileID,
                        side: "right"
                    )
                }
            } header: {
                Text("Buds and case")
            }

            Section {
                Group {
                    if model.ringing {
                        Button {
                            model.ringing = false
                        } label: {
                            Label("Stop ringing", systemImage: "bell.slash.fill")
                        }
                        .tint(.red)
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button {
                            model.ringing = true
                        } label: {
                            Label("Find my buds", systemImage: "bell")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .controlSize(.large)
            } header: {
                Text("Find my buds")
            } footer: {
                Text("The buds ring for 30 s, or until you stop them here. A shut lid turns their radio off, so they cannot answer.")
            }
        }
        .formStyle(.grouped)
    }

    private var caseState: String {
        let lid = buds.caseState.lidOpen ? "Lid open" : "Lid shut"
        return buds.caseState.pluggedIn ? "\(lid) · Docked" : "\(lid) · Not docked"
    }

    private func budState(_ bud: BudsSnapshot.Bud) -> String {
        bud.charging ? "\(bud.placement.rawValue) · Charging" : bud.placement.rawValue
    }

    /// Starts where the object name starts: past the icon, its gap and the row inset.
    private var divider: some View {
        Divider()
            .padding(.leading, Metric.icon + Metric.iconGap)
    }

    private func row(
        symbol: String,
        title: String,
        state: String,
        battery: Int,
        profile: Binding<GestureProfile.ID>? = nil,
        side: String? = nil
    ) -> some View {
        HStack(spacing: 0) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(.secondary)
                .frame(width: Metric.icon, alignment: .center)
                .accessibilityHidden(true)

            Spacer().frame(width: Metric.iconGap)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(title)
                    .font(.body.weight(.medium))
                Text(state)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize()
            }

            Spacer(minLength: 16)

            profileColumn(profile, side: side)

            Spacer().frame(width: Metric.popupGap)

            HStack(spacing: 8) {
                Capsule()
                    .fill(.quaternary)
                    .frame(width: Metric.barWidth, height: Metric.barHeight)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(battery > 20 ? Color.accentColor : .red)
                            .frame(width: Metric.barWidth * CGFloat(battery) / 100, height: Metric.barHeight)
                    }
                    .accessibilityHidden(true)
                Text("\(battery)%")
                    .font(.callout.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .frame(width: Metric.percent, alignment: .trailing)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Battery \(battery) percent")
        }
        .padding(.vertical, Metric.rowPadding)
    }

    @ViewBuilder
    private func profileColumn(
        _ selection: Binding<GestureProfile.ID>?,
        side: String?
    ) -> some View {
        Group {
            if let selection, let side {
                Picker("\(side.capitalized) gesture profile", selection: selection) {
                    ForEach(model.profiles) { profile in
                        Text(profile.name).tag(profile.id)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .accessibilityLabel("\(side.capitalized) gesture profile")
            } else {
                Color.clear
            }
        }
        .frame(width: Metric.popup, height: 24, alignment: .trailing)
    }
}

#Preview {
    OverviewPane(model: BudsModel(snapshot: .connected))
        .frame(width: 800, height: 520)
}
