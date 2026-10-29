import Foundation

/// Measured sample states, for previews and for the app before a radio exists.
///
/// Nothing here is invented: each snapshot is the shape of a real read from
/// `0x064414`, fw `155.155.100`, including the connection states that are normal
/// rather than failures.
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
