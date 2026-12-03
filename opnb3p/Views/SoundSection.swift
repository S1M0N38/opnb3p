import SwiftUI

/// Noise control, listening behaviour, equaliser and BassWave.
///
/// One noise control, not two. A picker that grows a second picker depending on
/// its first value is a two-step flow for a one-step decision; the model keeps
/// the mode/level split the firmware uses, this section shows the five states.
struct SoundSection: View {
    @Bindable var model: BudsModel

    var body: some View {
        Section {
            Picker("Noise control", selection: $model.noise) {
                ForEach(BudsModel.Noise.allCases) { noise in
                    Text(noise.rawValue).tag(noise)
                }
            }
            .accessibilityLabel("Noise control")
            .accessibilityIdentifier(AXID.noiseControl)

            Toggle("Game mode", isOn: $model.gameMode)
                .toggleStyle(.switch)
                .accessibilityIdentifier(AXID.gameMode)

            Toggle("Auto play / pause", isOn: $model.autoPlayPause)
                .toggleStyle(.switch)
                .accessibilityIdentifier(AXID.autoPlayPause)
        } header: {
            Text("Listening")
        }

        Section {
            Toggle("BassWave™", isOn: $model.bassOn)
                .toggleStyle(.switch)
                .accessibilityIdentifier(AXID.bassWave)

            LabeledContent("Level") {
                HStack(spacing: 8) {
                    Slider(
                        value: Binding(
                            get: { Double(model.bass) },
                            set: { model.bass = Int($0.rounded()) }
                        ),
                        in: -10...10
                    )
                    .accessibilityLabel("BassWave level")
                    .accessibilityIdentifier(AXID.bassWaveLevel)

                    Text(model.bass > 0 ? "+\(model.bass)" : "\(model.bass)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .trailing)
                }
            }
            .disabled(!model.bassOn)

            Picker("Preset", selection: $model.eqPreset) {
                ForEach(BudsModel.EQPreset.allCases) { preset in
                    Text(preset.rawValue).tag(preset)
                }
            }
            .accessibilityIdentifier(AXID.eqPreset)

            if model.eqPreset == .custom {
                EQCurve(gains: model.gains)

                ForEach(Array(BudsModel.bands.enumerated()), id: \.offset) { index, band in
                    LabeledContent(band) {
                        HStack(spacing: 8) {
                            Slider(
                                value: Binding(
                                    get: { Double(model.gains[index]) },
                                    set: { model.gains[index] = Int($0.rounded()) }
                                ),
                                in: -10...10
                            )
                            .accessibilityLabel(String(localized: "\(band) gain"))
                            .accessibilityIdentifier(AXID.eqBand(index))

                            Text(model.gains[index] > 0 ? "+\(model.gains[index])" : "\(model.gains[index])")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 28, alignment: .trailing)
                        }
                    }
                }
            }
        } header: {
            Text("Equaliser")
        }
    }
}

#Preview("Preset") {
    Form {
        SoundSection(model: BudsModel(snapshot: .connected))
    }
    .formStyle(.grouped)
    .frame(width: 680, height: 420)
}

#Preview("Custom") {
    Form {
        SoundSection(model: {
            let model = BudsModel(snapshot: .connected)
            model.eqPreset = .custom
            return model
        }())
    }
    .formStyle(.grouped)
    .frame(width: 680, height: 660)
}
