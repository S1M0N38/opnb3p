import SwiftUI

// Round 1 of the design loop: eight shells, one content set.
//
// These are prototypes, not the app. Nothing here reads a device, runs a timer or
// wires an action. Only the arrangement and the chrome change between variants, so
// a comparison says something about the shell and nothing about the missing logic.

// MARK: - Shared content blocks
//
// The same facts appear in every variant. A block is a feature group; a variant
// decides where it goes.

struct R1BudsBlock: View {
    var buds: BudsSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            R1BudLine(title: "Left", bud: buds.left)
            R1BudLine(title: "Right", bud: buds.right)
            HStack {
                Label("Case", systemImage: "earbuds.case")
                Spacer()
                Text(buds.caseState.lidOpen ? "Lid open" : "Lid shut")
                    .font(.callout).foregroundStyle(.secondary)
                Text(buds.caseState.pluggedIn ? "Charging" : "Not docked")
                    .font(.caption).foregroundStyle(.secondary)
                R1Meter(level: buds.caseState.battery)
            }
        }
    }
}

struct R1BudLine: View {
    var title: String
    var bud: BudsSnapshot.Bud

    var body: some View {
        HStack {
            Label(title, systemImage: title == "Left" ? "earbuds.in.ear.left" : "earbuds.in.ear.right")
            Spacer()
            Text(bud.placement.rawValue).font(.callout).foregroundStyle(.secondary)
            if bud.charging {
                Image(systemName: "bolt.fill").font(.caption).foregroundStyle(.green)
                    .accessibilityLabel("Charging")
            }
            R1Meter(level: bud.battery)
            Text("\(bud.battery)%")
                .font(.callout).monospacedDigit()
                .frame(width: 44, alignment: .trailing)
        }
    }
}

struct R1Meter: View {
    var level: Int

    var body: some View {
        ProgressView(value: Double(level), total: 100)
            .progressViewStyle(.linear)
            .frame(width: 68)
            .accessibilityLabel("Battery \(level) percent")
    }
}

struct R1NoiseBlock: View {
    var buds: BudsSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Noise control", selection: .constant(buds.noise)) {
                ForEach(BudsSnapshot.Noise.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Text("Takes effect on a bud in an ear. No host traffic: the buds decide locally.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct R1SoundBlock: View {
    var buds: BudsSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("Equalizer", value: buds.eq)
            HStack {
                Text("BassWave")
                Slider(value: .constant(Double(buds.bass)), in: -5...5, step: 1)
                Text(buds.bass > 0 ? "+\(buds.bass)" : "\(buds.bass)")
                    .monospacedDigit().frame(width: 28, alignment: .trailing)
            }
        }
    }
}

struct R1TogglesBlock: View {
    var buds: BudsSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle("Game mode", isOn: .constant(buds.gameMode))
            Toggle("Auto play/pause", isOn: .constant(buds.autoPlayPause))
            Toggle("Wear detection", isOn: .constant(buds.wearDetection))
        }
    }
}

struct R1DualConnectBlock: View {
    var buds: BudsSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Dual connection", isOn: .constant(buds.multipoint))
            ForEach(buds.hosts) { host in
                HStack {
                    Text(host.name)
                    Spacer()
                    Text(host.isActive ? "Playing" : "Standby")
                        .font(.caption)
                        .foregroundStyle(host.isActive ? .primary : .secondary)
                }
            }
            Button("Add a device…") {}
                .controlSize(.small)
        }
    }
}

struct R1GestureBlock: View {
    var buds: BudsSnapshot
    var side: BudsSnapshot.Side

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(buds.rows.filter { $0.side == side }) { row in
                HStack {
                    Text(row.gesture.rawValue)
                        .frame(width: 132, alignment: .leading)
                    Picker("", selection: .constant(row.action)) {
                        ForEach(BudsSnapshot.Action.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .labelsHidden()
                    if row.isChanged {
                        Text("changed")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
    }
}

struct R1RingBlock: View {
    var body: some View {
        HStack {
            Button("Ring the buds") {}
                .buttonStyle(.borderedProminent)
            Text("Stops on its own after 30 s, or when they go back in the case.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}

struct R1Header: View {
    var buds: BudsSnapshot

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "earbuds")
                .font(.title2.weight(.light))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("OnePlus Nord Buds 3 Pro").font(.headline)
                Text(buds.link.detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(buds.link.title)
                .font(.caption.weight(.medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(.quaternary, in: Capsule())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}

// MARK: - 1 · Sidebar and detail
//
// The Settings-shaped answer: a map on the left, one pane on the right.

struct R1Sidebar: View {
    var buds: BudsSnapshot

    enum Pane: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case sound = "Sound"
        case gestures = "Gestures"
        case connection = "Connection"

        var id: String { rawValue }

        var symbol: String {
            switch self {
            case .overview: "earbuds"
            case .sound: "waveform"
            case .gestures: "hand.tap"
            case .connection: "person.2.wave.2"
            }
        }
    }

    @State private var pane: Pane? = .overview

    var body: some View {
        NavigationSplitView {
            List(Pane.allCases, selection: $pane) { item in
                Label(item.rawValue, systemImage: item.symbol).tag(item)
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 180)
        } detail: {
            VStack(spacing: 0) {
                R1Header(buds: buds)
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        content
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                }
            }
        }
        .frame(minWidth: 720, minHeight: 480)
    }

    @ViewBuilder private var content: some View {
        switch pane ?? .overview {
        case .overview:
            R1BudsBlock(buds: buds)
            Divider()
            R1NoiseBlock(buds: buds)
            Divider()
            R1RingBlock()
        case .sound:
            R1SoundBlock(buds: buds)
            Divider()
            R1NoiseBlock(buds: buds)
        case .gestures:
            Text("Right").font(.subheadline.weight(.semibold))
            R1GestureBlock(buds: buds, side: .right)
            Text("Left").font(.subheadline.weight(.semibold))
            R1GestureBlock(buds: buds, side: .left)
        case .connection:
            R1DualConnectBlock(buds: buds)
            Divider()
            R1TogglesBlock(buds: buds)
        }
    }
}

// MARK: - 2 · One scrollable dashboard
//
// No navigation at all: every feature on one page, in cards.

struct R1Dashboard: View {
    var buds: BudsSnapshot

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                R1Header(buds: buds)
                card("Buds and case") { R1BudsBlock(buds: buds) }
                card("Noise control") { R1NoiseBlock(buds: buds) }
                card("Sound") { R1SoundBlock(buds: buds) }
                card("Tap and hold") {
                    HStack(alignment: .top, spacing: 24) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Right").font(.subheadline.weight(.semibold))
                            R1GestureBlock(buds: buds, side: .right)
                        }
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Left").font(.subheadline.weight(.semibold))
                            R1GestureBlock(buds: buds, side: .left)
                        }
                    }
                }
                HStack(alignment: .top, spacing: 14) {
                    card("Connection") { R1DualConnectBlock(buds: buds) }
                    card("Behaviour") { R1TogglesBlock(buds: buds) }
                }
                card("Find my buds") { R1RingBlock() }
            }
            .padding(16)
        }
        .frame(minWidth: 760, minHeight: 620)
        .background(.background.secondary)
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.subheadline.weight(.semibold))
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.quaternary))
    }
}

// MARK: - 3 · Segmented tabs
//
// One narrow column, tabs across the top, a grouped Form underneath.

struct R1Tabs: View {
    var buds: BudsSnapshot

    enum Tab: String, CaseIterable, Identifiable {
        case status = "Status", sound = "Sound", gestures = "Gestures", more = "More"
        var id: String { rawValue }
    }

    @State private var tab: Tab = .status

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(12)
            Divider()
            Form {
                switch tab {
                case .status:
                    Section("Buds and case") { R1BudsBlock(buds: buds) }
                    Section("Noise control") { R1NoiseBlock(buds: buds) }
                    Section("Find my buds") { R1RingBlock() }
                case .sound:
                    Section("Sound") { R1SoundBlock(buds: buds) }
                case .gestures:
                    Section("Right") { R1GestureBlock(buds: buds, side: .right) }
                    Section("Left") { R1GestureBlock(buds: buds, side: .left) }
                case .more:
                    Section("Dual connection") { R1DualConnectBlock(buds: buds) }
                    Section("Behaviour") { R1TogglesBlock(buds: buds) }
                    Section("Device") {
                        LabeledContent("Firmware", value: buds.firmware)
                        LabeledContent("Profile", value: buds.profile)
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(minWidth: 520, minHeight: 560)
    }
}

// MARK: - 4 · Device inspector
//
// Status in the titlebar subtitle, controls as an inspector list, one dense column
// that reads top to bottom like a spec sheet.

struct R1Inspector: View {
    var buds: BudsSnapshot

    var body: some View {
        List {
            Section {
                R1BudsBlock(buds: buds)
            }
            Section("Noise control") {
                R1NoiseBlock(buds: buds)
            }
            Section("Gestures") {
                R1GestureBlock(buds: buds, side: .right)
                R1GestureBlock(buds: buds, side: .left)
            }
            Section("Sound") {
                R1SoundBlock(buds: buds)
            }
            Section("Connection") {
                R1DualConnectBlock(buds: buds)
            }
            Section("Behaviour") {
                R1TogglesBlock(buds: buds)
            }
            Section {
                R1RingBlock()
            }
        }
        .listStyle(.inset)
        .navigationTitle("OnePlus Nord Buds 3 Pro")
        .navigationSubtitle("\(buds.link.title) · fw \(buds.firmware) · L \(buds.left.battery)% R \(buds.right.battery)%")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                } label: {
                    Label("Ring", systemImage: "bell")
                }
                .help("Ring the buds")
            }
        }
        .frame(minWidth: 620, minHeight: 620)
    }
}

// MARK: - 5 · Compact panel
//
// A 340-point control panel: the three things you do daily, nothing else.

struct R1Compact: View {
    var buds: BudsSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "earbuds")
                    .font(.title3.weight(.light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("Nord Buds 3 Pro").font(.headline)
                Spacer()
                Circle()
                    .fill(buds.link.isLive ? .green : .orange)
                    .frame(width: 7, height: 7)
                    .accessibilityLabel(buds.link.title)
            }

            HStack(spacing: 18) {
                R1Dial(title: "L", level: buds.left.battery, placement: buds.left.placement)
                R1Dial(title: "R", level: buds.right.battery, placement: buds.right.placement)
                R1Dial(title: "Case", level: buds.caseState.battery, placement: nil)
            }
            .frame(maxWidth: .infinity)

            Picker("", selection: .constant(buds.noise)) {
                ForEach(BudsSnapshot.Noise.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            Button {
            } label: {
                Label("Ring the buds", systemImage: "bell")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)

            Divider()

            HStack(spacing: 12) {
                Toggle("Game mode", isOn: .constant(buds.gameMode)).toggleStyle(.switch).labelsHidden()
                Text("Game mode").font(.callout)
                Spacer()
                Toggle("Auto pause", isOn: .constant(buds.autoPlayPause)).toggleStyle(.switch).labelsHidden()
                Text("Auto pause").font(.callout)
            }

            Button("Gestures and settings…") {}
                .buttonStyle(.link)
                .controlSize(.small)
        }
        .padding(18)
        .frame(width: 340)
    }
}

struct R1Dial: View {
    var title: String
    var level: Int
    var placement: BudsSnapshot.Placement?

    var body: some View {
        VStack(spacing: 4) {
            Gauge(value: Double(level), in: 0...100) {
                Text(title)
            } currentValueLabel: {
                Text("\(level)")
                    .font(.callout).monospacedDigit()
            }
            .gaugeStyle(.accessoryCircular)
            .tint(level > 20 ? .primary : .red)
            Text(title).font(.caption).foregroundStyle(.secondary)
            if let placement {
                Text(placement.rawValue)
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }
}

// MARK: - 6 · Profiles first
//
// The gesture profile is the document. Live status is a thin strip; everything
// else sits behind the profile you are editing.

struct R1Profiles: View {
    var buds: BudsSnapshot

    enum Side: String, CaseIterable, Identifiable {
        case right = "Right bud", left = "Left bud"
        var id: String { rawValue }
    }

    @State private var side: Side = .right
    @State private var profile: String? = "Everyday"

    private let profiles = ["Everyday", "Music on the left", "Assistant on the right", "Factory"]

    var body: some View {
        NavigationSplitView {
            List(profiles, id: \.self, selection: $profile) { name in
                Label(name, systemImage: name == "Factory" ? "arrow.uturn.backward" : "square.stack.3d.up")
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210)
            .safeAreaInset(edge: .bottom) {
                Button {
                } label: {
                    Label("New profile", systemImage: "plus")
                }
                .buttonStyle(.borderless)
                .padding(10)
            }
        } detail: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Text(buds.link.title)
                        .font(.caption)
                    Text("L \(buds.left.battery)% · R \(buds.right.battery)% · \(buds.noise.rawValue)")
                        .font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Text("2 of 10 rows changed").font(.caption).foregroundStyle(.orange)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.background.secondary)

                Divider()

                VStack(alignment: .leading, spacing: 14) {
                    Text(profile ?? "Everyday").font(.title2.weight(.semibold))
                    Picker("", selection: $side) {
                        ForEach(Side.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 260)

                    R1GestureBlock(
                        buds: buds,
                        side: side == .right ? .right : .left
                    )

                    Divider()

                    HStack {
                        Button("Apply to \(side == .right ? "right" : "left") bud") {}
                            .buttonStyle(.borderedProminent)
                        Button("Revert") {}
                        Spacer()
                        Text("Writes all 10 rows").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(20)
                Spacer()
            }
        }
        .frame(minWidth: 780, minHeight: 520)
    }
}

// MARK: - 7 · Spatial device card
//
// The buds drawn where they are, gestures attached to the bud they belong to.

struct R1Spatial: View {
    var buds: BudsSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            R1Header(buds: buds)
            Divider()
            HStack(alignment: .top, spacing: 24) {
                budCard(title: "Left", systemImage: "earbuds.in.ear.left", bud: buds.left, side: .left)
                budCard(title: "Right", systemImage: "earbuds.in.ear.right", bud: buds.right, side: .right)
            }
            Divider()
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Noise control").font(.subheadline.weight(.semibold))
                    R1NoiseBlock(buds: buds)
                }
                .frame(width: 320, alignment: .leading)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Case").font(.subheadline.weight(.semibold))
                    R1Dial(title: "Case", level: buds.caseState.battery, placement: nil)
                    Text(buds.caseState.pluggedIn ? "On the charger" : "Not docked")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
            }
            Spacer()
            R1RingBlock()
        }
        .padding(18)
        .frame(minWidth: 820, minHeight: 560)
    }

    private func budCard(
        title: String,
        systemImage: String,
        bud: BudsSnapshot.Bud,
        side: BudsSnapshot.Side
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(bud.placement.rawValue).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                R1Dial(title: title, level: bud.battery, placement: nil)
            }
            R1GestureBlock(buds: buds, side: side)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - 8 · Tile grid
//
// A home screen of tiles, each a state you can read at a glance and click to
// expand. Deliberately not a list, so the comparison has one outlier.

struct R1Tiles: View {
    var buds: BudsSnapshot

    private let columns = [GridItem(.adaptive(minimum: 190), spacing: 12)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Image(systemName: "earbuds")
                        .font(.title2.weight(.light))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Nord Buds 3 Pro").font(.headline)
                        Text(buds.link.title).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(buds.profile).font(.caption).foregroundStyle(.secondary)
                }

                LazyVGrid(columns: columns, spacing: 12) {
                    tile("Noise control", value: buds.noise.rawValue, symbol: "ear") { R1NoiseBlock(buds: buds) }
                    tile("Left", value: "\(buds.left.battery)% · \(buds.left.placement.rawValue)", symbol: "earbuds.in.ear.left") {
                        R1BudLine(title: "Left", bud: buds.left)
                    }
                    tile("Right", value: "\(buds.right.battery)% · \(buds.right.placement.rawValue)", symbol: "earbuds.in.ear.right") {
                        R1BudLine(title: "Right", bud: buds.right)
                    }
                    tile("Case", value: "\(buds.caseState.battery)%", symbol: "earbuds.case") {
                        R1BudsBlock(buds: buds)
                    }
                    tile("Gestures", value: "2 changed", symbol: "hand.tap") {
                        R1GestureBlock(buds: buds, side: .right)
                    }
                    tile("Dual connection", value: buds.multipoint ? "On · \(buds.hosts.count) hosts" : "Off", symbol: "person.2.wave.2") {
                        R1DualConnectBlock(buds: buds)
                    }
                    tile("Game mode", value: buds.gameMode ? "On" : "Off", symbol: "gamecontroller") {
                        R1TogglesBlock(buds: buds)
                    }
                    tile("Find my buds", value: "Ring", symbol: "bell") {
                        R1RingBlock()
                    }
                }
            }
            .padding(16)
        }
        .frame(minWidth: 800, minHeight: 620)
        .background(.background.secondary)
    }

    private func tile<Content: View>(
        _ title: String,
        value: String,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text(title).font(.subheadline.weight(.semibold))
            }
            Text(value)
                .font(.callout)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(.quaternary))
    }
}

// MARK: - Previews
//
// One preview per variant. The name is how a review refers to the picture.

#Preview("R1 · Sidebar") {
    R1Sidebar(buds: .connected)
}

#Preview("R1 · Dashboard") {
    R1Dashboard(buds: .connected)
}

#Preview("R1 · Tabs") {
    R1Tabs(buds: .connected)
}

#Preview("R1 · Inspector") {
    R1Inspector(buds: .connected)
}

#Preview("R1 · Compact") {
    R1Compact(buds: .connected)
}

#Preview("R1 · Profiles") {
    R1Profiles(buds: .connected)
}

#Preview("R1 · Spatial") {
    R1Spatial(buds: .connected)
}

#Preview("R1 · Tiles") {
    R1Tiles(buds: .connected)
}

#Preview("R1 · Asleep in case") {
    R1Dashboard(buds: .asleepInCase)
}

#Preview("R1 · Phone has the buds") {
    R1Sidebar(buds: .phoneHasBuds)
}
