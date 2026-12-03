import SwiftUI

/// The gesture library: one section per profile, five pickers and a name.
///
/// The header is the card title — the profile's name and which buds it is applied
/// to — and the name is edited in the first row. Nothing here hands the Form a
/// fixed width, a rounded background or a 48 pt height it did not ask for.
struct GesturesSection: View {
    @Bindable var model: BudsModel
    @State private var profileToDelete: GestureProfile?

    var body: some View {
        Group {
            ForEach(Array($model.profiles.enumerated()), id: \.element.id) { index, profile in
                Section {
                    TextField("Profile name", text: profile.name)
                        .accessibilityIdentifier(AXID.profileName(index))

                    ForEach(profile.steps) { $step in
                        GestureActionRow(
                            model: model,
                            profile: profile.wrappedValue,
                            step: $step,
                            identifier: AXID.gestureAction(index, step.gesture)
                        )
                    }

                    Button("Delete Profile", role: .destructive) {
                        profileToDelete = profile.wrappedValue
                    }
                    .disabled(model.profiles.count == 1)
                    .accessibilityIdentifier(AXID.profileDelete(index))
                } header: {
                    HStack(spacing: 8) {
                        Text(profile.wrappedValue.name)
                        if let sides = sides(profile.wrappedValue) {
                            Text(sides)
                                .foregroundStyle(.secondary)
                        }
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
                .frame(maxWidth: .infinity, alignment: .leading)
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

    /// "Left · Right", or nothing when neither bud uses the profile.
    private func sides(_ profile: GestureProfile) -> String? {
        let used = BudsSnapshot.Side.allCases.filter { side in
            switch side {
            case .left: model.leftProfileID == profile.id
            case .right: model.rightProfileID == profile.id
            }
        }
        guard !used.isEmpty else { return nil }
        return used.map(\.rawValue).joined(separator: " · ")
    }
}

#Preview {
    Form {
        GesturesSection(model: BudsModel(snapshot: .connected))
    }
    .formStyle(.grouped)
    .frame(width: 680, height: 760)
}

/// One gesture's action. Editing it is a write when a bud is running that profile, so the picker talks
/// to the model instead of binding straight into the library array.
private struct GestureActionRow: View {
    let model: BudsModel
    let profile: GestureProfile
    @Binding var step: GestureStep
    let identifier: String

    var body: some View {
        Picker(step.gesture.rawValue, selection: selection) {
            ForEach(BudsSnapshot.Action.allCases, id: \.self) { candidate in
                Text(candidate.rawValue).tag(candidate)
            }
        }
        .accessibilityIdentifier(identifier)
    }

    private var selection: Binding<BudsSnapshot.Action> {
        Binding(
            get: { step.action },
            set: { model.setAction($0, for: step.gesture, in: profile.id) }
        )
    }
}
