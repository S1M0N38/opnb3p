import SwiftUI

/// The gesture library. One card per profile: the editable name, the side chips
/// that show where it is applied, and the destructive trash, then five 48 pt
/// gesture rows. The toolbar owns add, so the pane has no plus.
struct GesturesSection: View {
    @Bindable var model: BudsModel
    @State private var profileToDelete: GestureProfile?

    var body: some View {
        Group {
            ForEach(Array($model.profiles.enumerated()), id: \.element.id) { index, profile in
                Section {
                    profileCard(profile, index: index)
                } header: {
                    if index == 0 {
                        Text("Profiles")
                    }
                }
            }

            Section {
                Button {
                    model.addProfile()
                } label: {
                    Label("New profile", systemImage: "plus")
                }
                .help("Create a gesture profile")
                .accessibilityIdentifier(AXID.addProfile)
            }
        }
        .confirmationDialog(
            "Delete “\(profileToDelete?.name ?? "this profile")”?",
            isPresented: Binding(
                get: { profileToDelete != nil },
                set: { if !$0 { profileToDelete = nil } }
            ),
            presenting: profileToDelete
        ) { profile in
            Button("Delete Profile", role: .destructive) {
                model.delete(profile)
            }
            Button("Cancel", role: .cancel) {}
        } message: { profile in
            Text("This removes “\(profile.name)” from the library.")
        }
    }

    /// The card content. The header band ends hard at the first row: no rule,
    /// no fade, no second surface.
    private func profileCard(_ profile: Binding<GestureProfile>, index: Int) -> some View {
        VStack(spacing: 0) {
            profileHeader(profile, index: index)

            ForEach(profile.steps) { $step in
                gestureRow($step, index: index)
                if step.id != profile.wrappedValue.steps.last?.id {
                    Divider()
                        .padding(.horizontal, 16)
                }
            }
        }
    }

    private func profileHeader(_ profile: Binding<GestureProfile>, index: Int) -> some View {
        HStack(spacing: 12) {
            TextField("Profile name", text: profile.name)
                .textFieldStyle(.plain)
                .labelsHidden()
                .font(.headline)
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(width: 136, height: 26, alignment: .leading)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
                .foregroundStyle(.primary)
                .accessibilityIdentifier(AXID.profileName(index))

            sideChips(for: profile.wrappedValue)

            Spacer(minLength: 12)

            deleteButton(for: profile.wrappedValue, index: index)
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(
            Color.primary.opacity(0.05),
            in: RoundedRectangle(cornerRadius: 10)
        )
    }

    /// Two independent chips when a profile is on both buds. Never “Both”.
    private func sideChips(for profile: GestureProfile) -> some View {
        HStack(spacing: 6) {
            ForEach(BudsSnapshot.Side.allCases, id: \.self) { side in
                if isUsed(side, by: profile) {
                    sideChip(side)
                }
            }
        }
    }

    private func sideChip(_ side: BudsSnapshot.Side) -> some View {
        HStack(spacing: 4) {
            Image(systemName: side == .left ? "earbuds.in.ear.left" : "earbuds.in.ear.right")
                .font(.system(size: 10))
            Text(side.rawValue)
                .font(.caption2.weight(.medium))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 2)
        .background(.quaternary.opacity(0.8), in: Capsule())
        .accessibilityLabel("Used on \(side.rawValue)")
    }

    private func isUsed(_ side: BudsSnapshot.Side, by profile: GestureProfile) -> Bool {
        switch side {
        case .left: model.leftProfileID == profile.id
        case .right: model.rightProfileID == profile.id
        }
    }

    private func deleteButton(for profile: GestureProfile, index: Int) -> some View {
        Button {
            profileToDelete = profile
        } label: {
            Image(systemName: "trash")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.red)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(model.profiles.count == 1)
        .help("Delete \(profile.name)")
        .accessibilityLabel("Delete \(profile.name)")
        .accessibilityIdentifier(AXID.profileDelete(index))
    }

    private func gestureRow(_ step: Binding<GestureStep>, index: Int) -> some View {
        HStack(spacing: 12) {
            Text(step.wrappedValue.gesture.rawValue)
                .font(.body)

            Spacer(minLength: 16)

            Picker(
                "\(step.wrappedValue.gesture.rawValue) action",
                selection: step.action
            ) {
                ForEach(BudsSnapshot.Action.allCases, id: \.self) { action in
                    Text(action.rawValue).tag(action)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(width: 220, alignment: .trailing)
            .accessibilityIdentifier(AXID.gestureAction(index, step.wrappedValue.gesture))
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
    }
}

#Preview {
    Form {
        GesturesSection(model: BudsModel(snapshot: .connected))
    }
    .formStyle(.grouped)
    .frame(width: 680, height: 760)
}
