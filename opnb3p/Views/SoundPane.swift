import SwiftUI

/// Noise control, listening behaviour, equaliser and BassWave.
struct SoundPane: View {
    @Bindable var model: BudsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Form {
            Section {
                Picker("Mode", selection: $model.noiseMode) {
                    ForEach(BudsModel.NoiseMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .padding(.vertical, 3)

                if model.noiseMode == .cancellation {
                    LabeledContent("Strength") {
                        GlassSegmentedControl(
                            options: BudsModel.NoiseLevel.allCases,
                            title: \.rawValue,
                            selection: $model.noiseLevel
                        )
                        .frame(width: 240)
                        .alignmentGuide(.firstTextBaseline) { $0.height / 2 + 4 }
                        .accessibilityLabel("Strength")
                    }
                }
            } header: {
                Text("Noise control")
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: model.noiseMode)

            Section {
                Toggle("Game mode", isOn: $model.gameMode)
                    .toggleStyle(.switch)
                    .padding(.vertical, 3)
                Toggle("Auto play/pause", isOn: $model.autoPlayPause)
                    .toggleStyle(.switch)
                    .padding(.vertical, 3)
            } header: {
                Text("Listening")
            }

            Section {
                Picker("Preset", selection: $model.eqPreset) {
                    ForEach(BudsModel.EQPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .padding(.vertical, 3)

                if model.eqPreset == .custom {
                    EQCurveEditor(gains: $model.gains)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 16)
                }

                HStack(spacing: 0) {
                    Text("BassWave™")
                    Spacer(minLength: 16)

                    if model.bassOn {
                        Slider(
                            value: Binding(
                                get: { Double(model.bass) },
                                set: { model.bass = Int($0.rounded()) }
                            ),
                            in: -10...10
                        )
                        .frame(width: 220)
                        .accessibilityLabel("BassWave level")

                        Text(model.bass > 0 ? "+\(model.bass)" : "\(model.bass)")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 32, alignment: .leading)
                            .padding(.leading, 12)
                    }

                    Toggle("BassWave", isOn: $model.bassOn)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .accessibilityLabel("BassWave")
                        .padding(.leading, model.bassOn ? 12 : 0)
                }
                .frame(height: 43)
                .padding(.horizontal, 3)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: model.bassOn)
            } header: {
                Text("Equaliser")
            }
        }
        .formStyle(.grouped)
    }

}

#Preview("Preset") {
    SoundPane(model: BudsModel(snapshot: .connected))
        .frame(width: 800, height: 560)
}

#Preview("Custom") {
    SoundPane(model: {
        let model = BudsModel(snapshot: .connected)
        model.eqPreset = .custom
        return model
    }())
    .frame(width: 800, height: 760)
}
