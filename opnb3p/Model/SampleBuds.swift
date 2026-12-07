import Foundation

/// Measured sample states: what the previews render, what the tests read, and the stand-in library a cold
/// start holds until the first read replaces it.
///
/// The shapes are measured: four pairing records in the `0112` layout, the rows `0108` answered, the noise
/// and battery values read on `0x064414`. The host names and addresses are stand-ins — the real ones belong
/// to someone's hardware and are not the app's business to publish.
extension BudsSnapshot {
    /// The rows `0108` answered for the right bud: play/pause, next, previous, assistant, nothing.
    static let rightActions: [Action] = [.playPause, .next, .previous, .assistant, .none]

    /// The rows for the left bud. It has no single-tap action and its hold cycles noise control.
    static let leftActions: [Action] = [.none, .next, .previous, .noise, .none]

    /// The library as the buds left the factory: one profile per bud, each holding that bud's own rows.
    /// Only a stand-in — the first gesture read replaces it with what the buds are running now.
    static let profiles: [GestureProfile] = [
        GestureProfile(name: "Left", actions: leftActions),
        GestureProfile(name: "Right", actions: rightActions),
    ]

    /// The pairing table in the `0112` shape: four records, the Mac and the phone linked.
    static let hostsForTesting: [Host] = [
        .init(mac: "A4:83:E7:2B:19:5F", name: "MacBook Air", isConnected: true, thisDevice: true, playing: false),
        .init(mac: "3C:52:82:9E:44:B7", name: "Pixel 8", isConnected: true, thisDevice: false, playing: false),
        .init(mac: "F0:2F:74:5A:8E:31", name: "thinkpad", isConnected: false, thisDevice: false, playing: false),
        .init(mac: "9C:6B:00:12:7D:F5", name: "ubuntu", isConnected: false, thisDevice: false, playing: false),
    ]

    /// Every sample is this reading with a few fields changed, so the differences between states are
    /// visible instead of buried in four near-identical literals.
    private static let base = BudsSnapshot(
        firmware: "155.155.100",
        left: .init(placement: .inEar, battery: 90, charging: false),
        right: .init(placement: .outOfCase, battery: 100, charging: false),
        caseState: .init(battery: 80, lidOpen: true, pluggedIn: false),
        noise: .high,
        eq: EQChoice.builtin[0],
        bass: 0,
        bassOn: true,
        multipoint: true,
        gameMode: false,
        autoPlayPause: true,
        hosts: hostsForTesting,
    )

    private static func variant(_ edit: (inout BudsSnapshot) -> Void) -> BudsSnapshot {
        var copy = base
        edit(&copy)
        return copy
    }

    /// Nothing linked: every record keeps its pairing, none is connected.
    private static let dormant = hostsForTesting.map { host in
        var copy = host
        copy.isConnected = false
        copy.playing = false
        return copy
    }

    static let connected = base

    /// The phone is the only host with a link, which is the state that is not a failure.
    static let phoneHasBuds = variant { snapshot in
        snapshot.left = .init(placement: .inCase, battery: 90, charging: false)
        snapshot.right = .init(placement: .inCase, battery: 100, charging: false)
        snapshot.hosts = dormant
    }

    static let asleepInCase = variant { snapshot in
        snapshot.left = .init(placement: .inCase, battery: 90, charging: true)
        snapshot.right = .init(placement: .inCase, battery: 100, charging: false)
        snapshot.caseState = .init(battery: 80, lidOpen: false, pluggedIn: false)
        snapshot.hosts = dormant
    }

    /// Permission was refused after the buds had already been read once, so the numbers are
    /// last-known, not unknown. Zeroes here would claim a dead battery.
    static let bluetoothDenied = variant { snapshot in
        snapshot.left = .init(placement: .inCase, battery: 90, charging: false)
        snapshot.right = .init(placement: .inCase, battery: 100, charging: false)
        snapshot.noise = .off
        snapshot.bass = 0
        snapshot.bassOn = false
        snapshot.multipoint = false
        snapshot.autoPlayPause = false
        snapshot.hosts = []
    }
}
