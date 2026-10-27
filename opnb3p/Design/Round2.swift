import SwiftUI

/// Round 2: the chosen shell, rebuilt on native containers.
///
/// Everything except the Overview grid is a grouped `Form`, so the inset sections,
/// the row rhythm and the materials are the system's, not ours. Still a prototype:
/// every edit lives in `@State` and never reaches a device.
struct R2Shell: View {
    var buds: BudsSnapshot
    var startPane: Pane

    init(buds: BudsSnapshot, startPane: Pane = .overview, startEQ: EQPreset = .balanced) {
        self.buds = buds
        self.startPane = startPane
        _pane = State(initialValue: startPane)
        _eqPreset = State(initialValue: startEQ)
    }

    enum Pane: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case sound = "Sound"
        case connections = "Connections"
        case gestures = "Gestures"

        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .overview: "earbuds"
            case .sound: "waveform"
            case .connections: "person.2.wave.2"
            case .gestures: "hand.tap"
            }
        }
    }

    /// Off and Transparency are modes; the three levels only exist under cancellation.
    enum NoiseMode: String, CaseIterable, Identifiable {
        case off = "Off"
        case transparency = "Transparency"
        case cancellation = "Noise cancellation"

        var id: String { rawValue }
    }

    enum NoiseLevel: String, CaseIterable, Identifiable {
        case low = "Low"
        case medium = "Medium"
        case deep = "Deep"

        var id: String { rawValue }
    }

    enum EQPreset: String, CaseIterable, Identifiable {
        case balanced = "Balanced"
        case clearVocals = "Clear Vocals"
        case bass = "Bass"
        case custom = "Custom"

        var id: String { rawValue }
    }

    /// The six bands the firmware applies, and the only six it accepts.
    static let bands = ["62 Hz", "250 Hz", "1 kHz", "4 kHz", "8 kHz", "16 kHz"]

    @State private var pane: Pane?
    @State private var profiles: [GestureProfile] = BudsSnapshot.profiles
    @State private var leftProfileID: GestureProfile.ID = BudsSnapshot.profiles[0].id
    @State private var rightProfileID: GestureProfile.ID = BudsSnapshot.profiles[1].id
    @State private var ringing = false
    @State private var noiseMode: NoiseMode = .cancellation
    @State private var noiseLevel: NoiseLevel = .deep
    @State private var gameMode = false
    @State private var autoPlayPause = true
    @State private var dualConnect = true
    @State private var eqPreset: EQPreset = .balanced
    @State private var customName = "Custom1"
    @State private var gains = [6, 0, -5, 0, 0, 0]
    @State private var bassOn = true
    @State private var bass = 2

    var body: some View {
        NavigationSplitView {
            List(Pane.allCases, selection: $pane) { item in
                Label(item.rawValue, systemImage: item.symbol).tag(item)
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 200)
        } detail: {
            detail
                .navigationTitle(pane?.rawValue ?? Pane.overview.rawValue)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        if pane == .gestures {
                            Button {
                                profiles.append(GestureProfile(name: "New profile", actions: BudsSnapshot.factoryActions))
                            } label: {
                                Label("New profile", systemImage: "plus")
                            }
                            .help("Create a gesture profile")
                        }
                    }
                }
        }
        .frame(minWidth: 900, minHeight: 620)
    }

    @ViewBuilder private var detail: some View {
        switch pane ?? .overview {
        case .overview: overview
        case .sound: sound
        case .connections: connections
        case .gestures: gestures
        }
    }

    // MARK: Overview

    private var overview: some View {
        Form {
            Section {
                HStack(alignment: .top, spacing: 0) {
                    caseColumn
                        .padding(.trailing, 16)
                    Divider()
                    budColumn(.left, bud: buds.left, profileID: $leftProfileID)
                        .padding(.horizontal, 16)
                    Divider()
                    budColumn(.right, bud: buds.right, profileID: $rightProfileID)
                        .padding(.leading, 16)
                }
                .padding(.vertical, 6)
            } header: {
                Text("Buds and case")
            }

            Section {
                Group {
                    if ringing {
                        Button {
                            ringing = false
                        } label: {
                            Label("Stop ringing", systemImage: "bell.slash.fill")
                        }
                        .tint(.red)
                        .buttonStyle(.borderedProminent)
                    } else {
                        Button {
                            ringing = true
                        } label: {
                            Label("Find my buds", systemImage: "bell")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .controlSize(.large)
            } header: {
                Text("Find my buds")
            } footer: {
                Text("The buds ring for 30 s, or until you stop them here. A shut lid turns their radio off, so they cannot answer.")
            }
        }
        .formStyle(.grouped)
    }

    private var caseColumn: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: "earbuds.case")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Spacer()
                R2Battery(level: buds.caseState.battery)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Case").font(.title3.weight(.semibold))
                Text(buds.caseState.lidOpen ? "Lid open" : "Lid shut")
                    .font(.callout).foregroundStyle(.secondary)
                Text(buds.caseState.pluggedIn ? "On the charger" : "Not docked")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func budColumn(
        _ side: BudsSnapshot.Side,
        bud: BudsSnapshot.Bud,
        profileID: Binding<GestureProfile.ID>
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                Image(systemName: side == .left ? "earbuds.in.ear.left" : "earbuds.in.ear.right")
                    .font(.system(size: 40, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Spacer()
                R2Battery(level: bud.battery)
            }
            HStack(spacing: 6) {
                Text(side.rawValue).font(.title3.weight(.semibold))
                if bud.charging {
                    Image(systemName: "bolt.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                        .accessibilityLabel("Charging")
                }
            }
            Text(bud.placement.rawValue)
                .font(.callout)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text("Gesture profile")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("Gesture profile", selection: profileID) {
                    ForEach(profiles) { profile in
                        Text(profile.name).tag(profile.id)
                    }
                }
                .labelsHidden()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Sound

    private var sound: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Picker("Mode", selection: $noiseMode) {
                        ForEach(NoiseMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    Picker("Level", selection: $noiseLevel) {
                        ForEach(NoiseLevel.allCases) { level in
                            Text(level.rawValue).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .disabled(noiseMode != .cancellation)
                }
            } header: {
                Text("Noise control")
            } footer: {
                Text("A bud has to be in an ear for a change to be audible.")
            }

            Section {
                Toggle("Game mode", isOn: $gameMode)
                    .toggleStyle(.switch)
                Toggle("Auto play/pause", isOn: $autoPlayPause)
                    .toggleStyle(.switch)
            } header: {
                Text("Listening")
            } footer: {
                Text("Game mode syncs audio with video. Auto play/pause pauses when you take a bud out and resumes when you put it back.")
            }

            Section {
                Picker("Preset", selection: $eqPreset) {
                    ForEach(EQPreset.allCases) { preset in
                        Text(preset.rawValue).tag(preset)
                    }
                }
            } header: {
                Text("Equaliser")
            } footer: {
                Text("Three presets and one custom slot on this device.")
            }

            if eqPreset == .custom {
                Section {
                    LabeledContent("Name") {
                        TextField("", text: $customName)
                            .textFieldStyle(.roundedBorder)
                            .labelsHidden()
                            .frame(width: 220)
                            .accessibilityLabel("Curve name")
                    }
                    ForEach(Self.bands.indices, id: \.self) { index in
                        LabeledContent(Self.bands[index]) {
                            HStack(spacing: 10) {
                                Slider(
                                    value: Binding(
                                        get: { Double(gains[index]) },
                                        set: { gains[index] = Int($0) }
                                    ),
                                    in: -6...6,
                                    step: 1
                                )
                                .frame(width: 240)
                                Text(gains[index] > 0 ? "+\(gains[index]) dB" : "\(gains[index]) dB")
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

            Section {
                Toggle("BassWave", isOn: $bassOn)
                    .toggleStyle(.switch)
                if bassOn {
                    LabeledContent("Level") {
                        HStack(spacing: 10) {
                            Slider(
                                value: Binding(get: { Double(bass) }, set: { bass = Int($0) }),
                                in: -10...10,
                                step: 1
                            )
                            .frame(width: 240)
                            Text(bass > 0 ? "+\(bass)" : "\(bass)")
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

    // MARK: Connections

    private var connections: some View {
        Form {
            Section {
                LabeledContent("Buds", value: buds.link.title)
                LabeledContent("Firmware", value: buds.firmware)
                LabeledContent("Last seen", value: buds.lastSeen)
            } header: {
                Text("Status")
            }

            Section {
                Toggle("Connect to two devices at once", isOn: $dualConnect)
                    .toggleStyle(.switch)
                if dualConnect {
                    ForEach(buds.hosts) { host in
                        LabeledContent(host.name, value: host.isActive ? "Playing" : "Standby")
                    }
                    Button("Add a device…") {}
                }
            } header: {
                Text("Dual connection")
            } footer: {
                Text("Audio follows one device at a time. The other one stays connected for calls.")
            }
        }
        .formStyle(.grouped)
    }

    // MARK: Gestures

    private var gestures: some View {
        Form {
            ForEach($profiles) { $profile in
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
                if leftProfileID == profile.id || rightProfileID == profile.id {
                    Text(activeLabel(
                        left: leftProfileID == profile.id,
                        right: rightProfileID == profile.id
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
                    var copy = profile
                    copy.id = UUID()
                    copy.name = profile.name + " copy"
                    profiles.append(copy)
                }
                Divider()
                Button("Delete", role: .destructive) {
                    profiles.removeAll { $0.id == profile.id }
                    if let first = profiles.first?.id {
                        if leftProfileID == profile.id { leftProfileID = first }
                        if rightProfileID == profile.id { rightProfileID = first }
                    }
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

// MARK: - Battery dial

struct R2Battery: View {
    var level: Int
    var size: CGFloat = 54

    private var tint: Color { level > 20 ? .accentColor : .red }

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 6)
            Circle()
                .trim(from: 0, to: Double(level) / 100)
                .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(level)%")
                .font(.system(size: size * 0.23, weight: .semibold))
                .monospacedDigit()
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Battery \(level) percent")
    }
}

// MARK: - Previews

#Preview("R2 · Overview") {
    R2Shell(buds: .connected)
        .frame(width: 1000, height: 700)
}

#Preview("R2 · Sound") {
    R2Shell(buds: .connected, startPane: .sound)
        .frame(width: 1000, height: 700)
}

#Preview("R2 · Connections") {
    R2Shell(buds: .connected, startPane: .connections)
        .frame(width: 1000, height: 700)
}

#Preview("R2 · Gestures") {
    R2Shell(buds: .connected, startPane: .gestures)
        .frame(width: 1000, height: 700)
}

#Preview("R2 · Custom EQ") {
    R2Shell(buds: .connected, startPane: .sound, startEQ: .custom)
        .frame(width: 1000, height: 700)
}
