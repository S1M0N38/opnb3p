import SwiftUI

/// Case, buds, battery and the gesture profile each bud is using.
struct OverviewPane: View {
    @Bindable var model: BudsModel

    private var buds: BudsSnapshot { model.snapshot }

    var body: some View {
        Form {
            Section {
                HStack(alignment: .top, spacing: 0) {
                    caseColumn
                        .padding(.trailing, 16)
                    Divider()
                    budColumn(.left, bud: buds.left, profileID: $model.leftProfileID)
                        .padding(.horizontal, 16)
                    Divider()
                    budColumn(.right, bud: buds.right, profileID: $model.rightProfileID)
                        .padding(.leading, 16)
                }
                .padding(.vertical, 6)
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

    private var caseColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: "earbuds.case")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Spacer()
                BatteryDial(level: buds.caseState.battery)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Case").font(.title3.weight(.semibold))
                Text(buds.caseState.lidOpen ? "Lid open" : "Lid shut")
                    .font(.callout).foregroundStyle(.secondary)
                Text(buds.caseState.pluggedIn ? "On the charger" : "Not docked")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func budColumn(
        _ side: BudsSnapshot.Side,
        bud: BudsSnapshot.Bud,
        profileID: Binding<GestureProfile.ID>
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: side == .left ? "earbuds.in.ear.left" : "earbuds.in.ear.right")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Spacer()
                BatteryDial(level: bud.battery)
            }
            HStack(spacing: 6) {
                Text(side.rawValue).font(.title3.weight(.semibold))
                if bud.charging {
                    Image(systemName: "bolt.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                        .accessibilityLabel("Charging")
                }
            }
            Text(bud.placement.rawValue)
                .font(.callout)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text("Gesture profile")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("Gesture profile", selection: profileID) {
                    ForEach(model.profiles) { profile in
                        Text(profile.name).tag(profile.id)
                    }
                }
                .labelsHidden()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    OverviewPane(model: BudsModel(snapshot: .connected))
        .frame(width: 800, height: 500)
}
