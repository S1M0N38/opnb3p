import SwiftUI

/// Noise control, listening behaviour, equaliser and BassWave.
struct SoundPane: View {
    @Bindable var model: BudsModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The mode is the rare, consequential choice, so it collapses into one pop-up
    /// row. Strength is the part people change often, so it is a direct control that
    /// exists only while cancellation is on — no disabled control, no hint.
    private let controlWidth: CGFloat = 240

    var body: some View {
        Form {
            Section {
                VStack(spacing: 0) {
                    HStack(spacing: 16) {
                        Text("Mode")
                        Spacer(minLength: 24)
                        Picker("Mode", selection: $model.noiseMode) {
                            ForEach(BudsModel.NoiseMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(width: controlWidth, alignment: .trailing)
                    }
                    .padding(.vertical, 10)

                    if model.noiseMode == .cancellation {
                        Divider()

                        HStack(spacing: 16) {
                            Text("Strength")
                            Spacer(minLength: 24)
                            Picker("Strength", selection: $model.noiseLevel) {
                                ForEach(BudsModel.NoiseLevel.allCases) { level in
                                    Text(level.rawValue).tag(level)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(width: controlWidth)
                        }
                        .padding(.vertical, 10)
                    }
                }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: model.noiseMode)
            } header: {
                Text("Noise control")
            }

            Section {
                VStack(spacing: 0) {
                    listeningRow("Game mode", isOn: $model.gameMode)
                    listeningRow("Auto play/pause", isOn: $model.autoPlayPause)
                }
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

    /// Two independent switches are peers: one unbroken card, no divider, and the
    /// switch rail shares the control column of the noise card above.
    private func listeningRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 16) {
            Text(title)
            Spacer(minLength: 24)
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityLabel(title)
        }
        .padding(.vertical, 12)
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
