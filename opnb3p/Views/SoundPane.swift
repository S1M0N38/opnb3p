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

                if model.noiseMode == .cancellation {
                    HStack(spacing: 16) {
                        Text("Strength")
                        Spacer(minLength: 24)
                        GlassSegmentedControl(
                            options: BudsModel.NoiseLevel.allCases,
                            title: \.rawValue,
                            selection: $model.noiseLevel
                        )
                        .frame(width: 240)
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
                Toggle("Auto play/pause", isOn: $model.autoPlayPause)
                    .toggleStyle(.switch)
            } header: {
                Text("Listening")
            }

            Section {
                Picker("Preset", selection: $model.eqPreset) {
                    ForEach(BudsModel.EQPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
            } header: {
                Text("Equaliser")
            } footer: {
                Text("Three presets and one custom slot on this device.")
            }

            if model.eqPreset == .custom {
                customCurve
            }

            Section {
                Toggle("BassWave", isOn: $model.bassOn)
                    .toggleStyle(.switch)
                if model.bassOn {
                    LabeledContent("Level") {
                        HStack(spacing: 10) {
                            Slider(
                                value: Binding(
                                    get: { Double(model.bass) },
                                    set: { model.bass = Int($0) }
                                ),
                                in: -10...10,
                                step: 1
                            )
                            .frame(width: 240)
                            Text(model.bass > 0 ? "+\(model.bass)" : "\(model.bass)")
                                .monospacedDigit()
                                .frame(width: 40, alignment: .trailing)
                        }
                    }
                }
            } header: {
                Text("Bass")
            } footer: {
                Text("The slider is the -10 to +10 range the buds report.")
            }
        }
        .formStyle(.grouped)
    }

    private var customCurve: some View {
        Section {
            LabeledContent("Name") {
                TextField("", text: $model.customName)
                    .textFieldStyle(.roundedBorder)
                    .labelsHidden()
                    .frame(width: 220)
                    .accessibilityLabel("Curve name")
            }
            ForEach(BudsModel.bands.indices, id: \.self) { index in
                LabeledContent(BudsModel.bands[index]) {
                    HStack(spacing: 10) {
                        Slider(
                            value: Binding(
                                get: { Double(model.gains[index]) },
                                set: { model.gains[index] = Int($0) }
                            ),
                            in: -6...6,
                            step: 1
                        )
                        .frame(width: 240)
                        Text(model.gains[index] > 0 ? "+\(model.gains[index]) dB" : "\(model.gains[index]) dB")
                            .monospacedDigit()
                            .frame(width: 56, alignment: .trailing)
                    }
                }
            }
        } header: {
            Text("Custom curve")
        } footer: {
            Text("Six bands, ×6 dB. Both limits come from the firmware, not from us.")
        }
    }
}

#Preview("Preset") {
    SoundPane(model: BudsModel(snapshot: .connected))
        .frame(width: 800, height: 560)
}

#Preview("Custom curve") {
    SoundPane(model: {
        let model = BudsModel(snapshot: .connected)
        model.eqPreset = .custom
        return model
    }())
    .frame(width: 800, height: 760)
}
