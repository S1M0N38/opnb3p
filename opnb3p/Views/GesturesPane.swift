import SwiftUI

/// The profile library. A profile is five gestures for one bud; the buds say which
/// profile they use.
struct GesturesPane: View {
    @Bindable var model: BudsModel

    var body: some View {
        Form {
            ForEach($model.profiles) { $profile in
                Section {
                    ForEach($profile.steps) { $step in
                        HStack(spacing: 12) {
                            Text(step.gesture.rawValue)
                            Spacer()
                            Picker("", selection: $step.action) {
                                ForEach(BudsSnapshot.Action.allCases, id: \.self) { action in
                                    Text(action.rawValue).tag(action)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 220)
                        }
                    }
                } header: {
                    header(for: $profile, profile: profile)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func header(
        for binding: Binding<GestureProfile>,
        profile: GestureProfile
    ) -> some View {
        HStack(spacing: 10) {
            TextField("Profile name", text: binding.name)
                .textFieldStyle(.plain)
                .labelsHidden()
                .font(.headline)
                .foregroundStyle(.primary)
                .frame(width: 200, alignment: .leading)

            Group {
                if model.leftProfileID == profile.id || model.rightProfileID == profile.id {
                    Text(activeLabel(
                        left: model.leftProfileID == profile.id,
                        right: model.rightProfileID == profile.id
                    ))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.accentColor, in: Capsule())
                    .foregroundStyle(.white)
                }
            }
            .frame(width: 128, alignment: .leading)

            Spacer()

            Menu {
                Button("Duplicate") {
                    model.duplicate(profile)
                }
                Divider()
                Button("Delete", role: .destructive) {
                    model.delete(profile)
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Profile actions")
        }
        .textCase(nil)
    }

    private func activeLabel(left: Bool, right: Bool) -> String {
        if left && right { return "In use · both" }
        return left ? "In use · left" : "In use · right"
    }
}

#Preview {
    GesturesPane(model: BudsModel(snapshot: .connected))
        .frame(width: 800, height: 760)
}
