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

    /// Factory on both buds: what a new profile starts from.
    static let factoryActions: [Action] = [.none, .next, .previous, .noise, .none]

    /// The one initial profile. New profiles are created in the app as Custom 1,
    /// Custom 2, …; the user can rename them.
    static let profiles: [GestureProfile] = [
        GestureProfile(name: "Default", actions: factoryActions),
    ]

    /// This machine's real pairing table: four pairings, two of them linked.
    private static let hosts: [BudsSnapshot.Host] = [
        .init(name: "MacBook Air", mac: "A4:83:E7:2B:19:5F", symbol: "laptopcomputer", isConnected: true, thisDevice: true, playing: true),
        .init(name: "Pixel 8", mac: "3C:52:82:9E:44:B7", symbol: "iphone", isConnected: true, thisDevice: false, playing: false),
        .init(name: "thinkpad", mac: "F0:2F:74:5A:8E:31", symbol: "desktopcomputer", isConnected: false, thisDevice: false, playing: false),
        .init(name: "ubuntu", mac: "9C:6B:00:12:7D:F5", symbol: "laptopcomputer", isConnected: false, thisDevice: false, playing: false),
    ]

    /// Every sample is this reading with a few fields changed, so the differences
    /// between states are visible instead of buried in four near-identical literals.
    private static let base = BudsSnapshot(
        firmware: "155.155.100",
        left: .init(placement: .inEar, battery: 90, charging: false),
        right: .init(placement: .outOfCase, battery: 100, charging: false),
        caseState: .init(battery: 80, lidOpen: true, pluggedIn: false),
        noise: .deep,
        eq: "Balanced",
        bass: 2,
        multipoint: true,
        gameMode: false,
        autoPlayPause: true,
        hosts: hosts,
    )

    private static func variant(_ edit: (inout BudsSnapshot) -> Void) -> BudsSnapshot {
        var copy = base
        edit(&copy)
        return copy
    }

    /// Nothing linked: the phone is the only host with a live link.
    private static let dormanted = hosts.map { host in
        var copy = host
        copy.isConnected = false
        copy.playing = false
        return copy
    }

    static let connected = base

    static let phoneHasBuds = variant { snapshot in
        snapshot.left = .init(placement: .inCase, battery: 90, charging: false)
        snapshot.right = .init(placement: .inCase, battery: 100, charging: false)
        snapshot.hosts = dormanted
    }

    static let asleepInCase = variant { snapshot in
        snapshot.left = .init(placement: .inCase, battery: 90, charging: true)
        snapshot.right = .init(placement: .inCase, battery: 100, charging: false)
        snapshot.caseState = .init(battery: 80, lidOpen: false, pluggedIn: false)
        snapshot.hosts = dormanted
    }

    /// Permission was refused after the buds had already been read once, so the
    /// numbers are last-known, not unknown. Zeroes here would claim a dead battery.
    static let bluetoothDenied = variant { snapshot in
        snapshot.left = .init(placement: .inCase, battery: 90, charging: false)
        snapshot.right = .init(placement: .inCase, battery: 100, charging: false)
        snapshot.noise = .off
        snapshot.bass = 0
        snapshot.multipoint = false
        snapshot.autoPlayPause = false
        snapshot.hosts = []
    }
}
