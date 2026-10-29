import SwiftUI

/// Noise control, listening behaviour, equaliser and BassWave.
struct SoundPane: View {
    @Bindable var model: BudsModel

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Picker("Mode", selection: $model.noiseMode) {
                        ForEach(BudsModel.NoiseMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    Picker("Level", selection: $model.noiseLevel) {
                        ForEach(BudsModel.NoiseLevel.allCases) { level in
                            Text(level.rawValue).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(model.noiseMode != .cancellation)
                }
            } header: {
                Text("Noise control")
            } footer: {
                Text("A bud has to be in an ear for a change to be audible.")
            }

            Section {
                Toggle("Game mode", isOn: $model.gameMode)
                    .toggleStyle(.switch)
                Toggle("Auto play/pause", isOn: $model.autoPlayPause)
                    .toggleStyle(.switch)
            } header: {
                Text("Listening")
            } footer: {
                Text("Game mode syncs audio with video. Auto play/pause pauses when you take a bud out and resumes when you put it back.")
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
