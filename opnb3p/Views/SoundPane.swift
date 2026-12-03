import SwiftUI

/// Noise control, listening behaviour, equaliser and BassWave.
struct SoundPane: View {
    @Bindable var model: BudsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// A native form row adds 21 pt around its content, so 27 pt lands on the
    /// 48 pt Overview row. The last row in a section rounds one point short.
    private let rowHeight: CGFloat = 27
    private let lastRowHeight: CGFloat = 28

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Text("Noise control")
                    Spacer(minLength: 16)

                    if model.noiseMode == .cancellation {
                        Picker("Strength", selection: $model.noiseLevel) {
                            ForEach(BudsModel.NoiseLevel.allCases) { level in
                                Text(level.rawValue).tag(level)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .accessibilityIdentifier(AXID.noiseStrength)
                    }

                    Picker("Noise control", selection: $model.noiseMode) {
                        ForEach(BudsModel.NoiseMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .accessibilityIdentifier(AXID.noiseControl)
                }
                .frame(height: rowHeight)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: model.noiseMode)

                Toggle("Game mode", isOn: $model.gameMode)
                    .toggleStyle(.switch)
                    .frame(height: rowHeight)
                    .accessibilityLabel("Game mode")
                    .accessibilityIdentifier(AXID.gameMode)
                Toggle("Auto play / pause", isOn: $model.autoPlayPause)
                    .toggleStyle(.switch)
                    .frame(height: lastRowHeight)
                    .accessibilityLabel("Auto play / pause")
                    .accessibilityIdentifier(AXID.autoPlayPause)
            } header: {
                Text("Listening")
            }

            Section {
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
                        .accessibilityIdentifier(AXID.bassWaveLevel)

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
                        .accessibilityIdentifier(AXID.bassWave)
                        .padding(.leading, model.bassOn ? 12 : 0)
                }
                .frame(height: rowHeight)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: model.bassOn)
                Picker("Preset", selection: $model.eqPreset) {
                    ForEach(BudsModel.EQPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
                .frame(height: lastRowHeight)
                .accessibilityLabel("Preset")
                .accessibilityIdentifier(AXID.eqPreset)

                if model.eqPreset == .custom {
                    EQCurveEditor(gains: $model.gains)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 16)
                }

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
