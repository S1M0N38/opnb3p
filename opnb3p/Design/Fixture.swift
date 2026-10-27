import Foundation

/// Preview-only device state. No radio exists yet, and the design loop needs a
/// connected bud long before CoreBluetooth lands.
///
/// Every value here was measured on `0x064414`, fw `155.155.100`. The action list
/// is the fw155 handler table: bytes 0x01 through 0x11 plus none. Bytes at 0x12
/// and up store on the device but never dispatch, so they are deliberately absent.
struct BudsSnapshot: Sendable {
    enum Link: Sendable {
        case connected, phoneHasBuds, asleepInCase, permissionDenied, noDevice

        var title: String {
            switch self {
            case .connected: "Connected"
            case .phoneHasBuds: "Phone has the buds"
            case .asleepInCase: "Asleep in case"
            case .permissionDenied: "Bluetooth permission needed"
            case .noDevice: "No buds found"
            }
        }

        var detail: String {
            switch self {
            case .connected: "Live"
            case .phoneHasBuds: "HeyMelody holds the channel on the paired phone"
            case .asleepInCase: "Lid shut: the radio is off, not a failed connection"
            case .permissionDenied: "Grant it in System Settings, then reconnect"
            case .noDevice: "Open the lid and bring the case within a metre"
            }
        }

        var isLive: Bool { self == .connected }
    }

    enum Placement: String, Sendable {
        case inCase = "In case", outOfCase = "Out of case", inEar = "In ear"
    }

    enum Noise: String, Sendable, CaseIterable {
        case off = "Off", transparency = "Transparency", low = "Low", medium = "Medium", deep = "Deep"
    }

    enum Side: String, Sendable, CaseIterable {
        case left = "Left", right = "Right"
    }

    enum Gesture: String, Sendable, CaseIterable {
        case single = "Single tap"
        case double = "Double tap"
        case triple = "Triple tap"
        case hold = "Touch and hold"
        case longHold = "Super-long press"
    }

    enum Action: String, Sendable, CaseIterable {
        case none = "None"
        case playPause = "Play/Pause"
        case music = "Open music"
        case assistant = "Voice assistant"
        case previous = "Previous track"
        case next = "Next track"
        case volume = "Volume"
        case noise = "Noise control"
        case favorites = "Favourite songs"
        case switchTrack = "Switch track"
        case volumeUp = "Volume up"
        case volumeDown = "Volume down"
        case switchDevice = "Switch devices"
        case answerCall = "Answer / end call"
        case rejectCall = "Reject call"
        case threeWay = "Three-way call"
        case gameMode = "Game mode"
    }

    struct Bud: Sendable {
        var placement: Placement
        var battery: Int
        var charging: Bool
    }

    struct CaseState: Sendable {
        var battery: Int
        var lidOpen: Bool
        var pluggedIn: Bool
    }

    struct GestureRow: Identifiable, Sendable {
        var id: String { "\(side.rawValue).\(gesture.rawValue)" }
        var side: Side
        var gesture: Gesture
        var action: Action
        var factoryAction: Action
        var isChanged: Bool { action != factoryAction }
    }

    struct Host: Identifiable, Sendable {
        var id = UUID()
        var name: String
        var isActive: Bool
    }

    var link: Link
    var firmware: String
    var left: Bud
    var right: Bud
    var caseState: CaseState
    var lastSeen: String
    var noise: Noise
    var eq: String
    var bass: Int
    var multipoint: Bool
    var gameMode: Bool
    var wearDetection: Bool
    var autoPlayPause: Bool
    var hosts: [Host]
    var rows: [GestureRow]
    var profile: String
}

// MARK: - A profile is five gestures for one bud

/// One gesture, the action it fires, and what the factory table said. A profile
/// holds these five and nothing about a side: the side is where you apply it.
struct GestureStep: Identifiable, Sendable {
    var id: BudsSnapshot.Gesture { gesture }
    var gesture: BudsSnapshot.Gesture
    var action: BudsSnapshot.Action
    var factoryAction: BudsSnapshot.Action

    var isChanged: Bool { action != factoryAction }
}

/// A named set of five gestures, applied to one bud at a time. The device stores a
/// whole table of ten rows, so applying a profile to the left bud rewrites the left
/// rows and writes the right rows back unchanged.
struct GestureProfile: Identifiable, Sendable {
    var id = UUID()
    var name: String
    var steps: [GestureStep]

    var changedCount: Int { steps.filter(\.isChanged).count }

    /// Five actions in `BudsSnapshot.Gesture.allCases` order.
    init(name: String, actions: [BudsSnapshot.Action]) {
        self.name = name
        self.steps = BudsSnapshot.Gesture.allCases.enumerated().map { index, gesture in
            GestureStep(
                gesture: gesture,
                action: actions[index],
                factoryAction: BudsSnapshot.factoryAction[gesture] ?? .none
            )
        }
    }
}

// MARK: - Fixtures

extension BudsSnapshot {
    /// Factory action for each gesture. Both buds ship the same table.
    static let factoryAction: [Gesture: Action] = [
        .single: .none,
        .double: .next,
        .triple: .previous,
        .hold: .noise,
        .longHold: .none,
    ]

    /// Builds the ten rows in `Gesture.allCases` order, left group first.
    static func makeRows(left: [Action], right: [Action]) -> [GestureRow] {
        var rows: [GestureRow] = []
        for (index, gesture) in Gesture.allCases.enumerated() {
            rows.append(.init(side: .left, gesture: gesture, action: left[index], factoryAction: factoryAction[gesture] ?? .none))
            rows.append(.init(side: .right, gesture: gesture, action: right[index], factoryAction: factoryAction[gesture] ?? .none))
        }
        return rows
    }

    /// The measured table: two rows on the right differ from factory.
    static let factoryRows: [GestureRow] = makeRows(
        left: [.none, .next, .previous, .noise, .none],
        right: [.playPause, .next, .previous, .assistant, .none]
    )

    /// Factory on both buds: what a new profile starts from.
    static let factoryActions: [Action] = [.none, .next, .previous, .noise, .none]

    /// The profile library. "Factory" is the reset target, not something you edit.
    static let profiles: [GestureProfile] = [
        GestureProfile(name: "Everyday", actions: [.playPause, .next, .previous, .assistant, .none]),
        GestureProfile(name: "Music", actions: [.playPause, .next, .previous, .volumeUp, .volumeDown]),
        GestureProfile(name: "Factory", actions: factoryActions),
    ]

    static let connected = BudsSnapshot(
        link: .connected,
        firmware: "155.155.100",
        left: .init(placement: .inEar, battery: 90, charging: false),
        right: .init(placement: .outOfCase, battery: 100, charging: false),
        caseState: .init(battery: 80, lidOpen: true, pluggedIn: false),
        lastSeen: "now",
        noise: .deep,
        eq: "Balanced",
        bass: 2,
        multipoint: true,
        gameMode: false,
        wearDetection: true,
        autoPlayPause: true,
        hosts: [.init(name: "MacBook Pro", isActive: true), .init(name: "Pixel 9", isActive: false)],
        rows: factoryRows,
        profile: "Everyday"
    )

    static let phoneHasBuds = BudsSnapshot(
        link: .phoneHasBuds,
        firmware: "155.155.100",
        left: .init(placement: .inCase, battery: 90, charging: false),
        right: .init(placement: .inCase, battery: 100, charging: false),
        caseState: .init(battery: 80, lidOpen: true, pluggedIn: false),
        lastSeen: "18:04",
        noise: .deep,
        eq: "Balanced",
        bass: 2,
        multipoint: true,
        gameMode: false,
        wearDetection: true,
        autoPlayPause: true,
        hosts: [.init(name: "MacBook Pro", isActive: false), .init(name: "Pixel 9", isActive: true)],
        rows: factoryRows,
        profile: "Everyday"
    )

    static let asleepInCase = BudsSnapshot(
        link: .asleepInCase,
        firmware: "155.155.100",
        left: .init(placement: .inCase, battery: 90, charging: true),
        right: .init(placement: .inCase, battery: 100, charging: false),
        caseState: .init(battery: 80, lidOpen: false, pluggedIn: false),
        lastSeen: "12:41",
        noise: .deep,
        eq: "Balanced",
        bass: 2,
        multipoint: true,
        gameMode: false,
        wearDetection: true,
        autoPlayPause: true,
        hosts: [.init(name: "MacBook Pro", isActive: false)],
        rows: factoryRows,
        profile: "Everyday"
    )

    static let bluetoothDenied = BudsSnapshot(
        link: .permissionDenied,
        firmware: "155.155.100",
        left: .init(placement: .inCase, battery: 0, charging: false),
        right: .init(placement: .inCase, battery: 0, charging: false),
        caseState: .init(battery: 0, lidOpen: true, pluggedIn: false),
        lastSeen: "—",
        noise: .off,
        eq: "Balanced",
        bass: 0,
        multipoint: false,
        gameMode: false,
        wearDetection: false,
        autoPlayPause: false,
        hosts: [],
        rows: [],
        profile: "Everyday"
    )
}
