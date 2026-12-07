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
                ForEach(BudsSnapshot.Noise.allCases) { noise in
                    Text(noise.rawValue).tag(noise)
                }
            }
            .disabled(model.isWritingNoise)
            .accessibilityLabel("Noise control")
            .accessibilityIdentifier(AXID.noiseControl)

            // Auto is stored as one mode and reported as the level it picks, so say which level
            // is in force instead of inventing names the firmware does not use.
            if model.noise == .auto {
                LabeledContent("Auto is applying") {
                    Text(model.effectiveNoise.rawValue)
                }
            }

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

            GainRow(
                label: "Level",
                value: $model.bass,
                range: model.bassRange,
                spoken: "BassWave level",
                identifier: AXID.bassWaveLevel
            )
            .disabled(!model.bassOn)

            Picker("Preset", selection: $model.eq) {
                ForEach(model.eqChoices) { choice in
                    Text(choice.name).tag(choice)
                }
            }
            .accessibilityIdentifier(AXID.eqPreset)

            if model.eq.isCustom {
                EQCurve(gains: model.gains)

                ForEach(Array(BudsModel.bands.enumerated()), id: \.offset) { index, band in
                    GainRow(
                        label: LocalizedStringKey(band),
                        value: $model.gains[index],
                        range: -6...6,
                        spoken: String(localized: "\(band) gain"),
                        identifier: AXID.eqBand(index)
                    )
                }
            }
        } header: {
            Text("Equaliser")
        }
    }

    /// BassWave's level and the six EQ bands are one control with one readout.
    private struct GainRow: View {
        let label: LocalizedStringKey
        @Binding var value: Int
        let range: ClosedRange<Int>
        let spoken: String
        let identifier: String

        var body: some View {
            LabeledContent(label) {
                HStack(spacing: 8) {
                    Slider(
                        value: Binding(
                            get: { Double(value) },
                            set: { value = Int($0.rounded()) }
                        ),
                        in: Double(range.lowerBound)...Double(range.upperBound)
                    )
                    .accessibilityLabel(spoken)
                    .accessibilityIdentifier(identifier)

                    Text(value > 0 ? "+\(value)" : "\(value)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .trailing)
                }
            }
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
            model.eq = EQChoice.builtin[0]
            return model
        }())
    }
    .formStyle(.grouped)
    .frame(width: 680, height: 660)
}
