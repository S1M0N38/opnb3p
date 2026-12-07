import Foundation
import Observation

/// The editable state of one pair of buds.
///
/// Every stored property below is a control on screen: pressing one runs a `didSet` that writes to the
/// buds, so the model is the seam between SwiftUI and the wire. Reads arrive through
/// `BudsSession`/`BudsReads` and land here under `fill`, which is what stops a read from being mistaken
/// for an edit and written straight back.
@Observable
final class BudsModel {
    /// The menu: the built-in presets plus the one custom curve, which is edited in place.
    var eqChoices: [EQChoice] = EQChoice.builtin + [EQChoice.custom(nil)]
    /// The stored custom curve, or nil when the buds hold none yet.
    var customRecord: EQRecord?

    /// The six bands the firmware applies, and the only six it accepts.
    static let bands = ["62 Hz", "250 Hz", "1 kHz", "4 kHz", "8 kHz", "16 kHz"]

    /// The transport. The model owns it so the views never touch CoreBluetooth.
    let device = BluetoothLink()

    /// What the buds last reported. Written only by `BudsSession`; the sections read it.
    var snapshot: BudsSnapshot

    /// Where the library is written. `.none` keeps a preview from overwriting the real one.
    let store: ProfileStore
    var profiles: [GestureProfile] { didSet { if profiles != oldValue { store.save(profiles) } } }
    var leftProfileID: GestureProfile.ID { didSet { onEdit(leftProfileID != oldValue) { await self.applyGestures(side: 1) } } }
    var rightProfileID: GestureProfile.ID { didSet { onEdit(rightProfileID != oldValue) { await self.applyGestures(side: 2) } } }
    var ringing = false { didSet { onEdit(ringing != oldValue) { await self.applyRing() } } }
    var link: Link
    /// When the readings below were last true. Without it a cold open cannot tell
    /// "no buds" from "buds asleep since lunch".
    var lastSeen: Date?
    /// The mode the app believes is in force. Reads answer with the *effect* — with Auto engaged they
    /// report the level it chose — so this is corrected by pushes, never guessed from a read alone.
    /// True while the noise mode is on its way to the buds, so the picker cannot queue a second choice.
    var isWritingNoise = false
    var noise: BudsSnapshot.Noise { didSet { onEdit(noise != oldValue) { await self.applyNoise() } } }
    /// What the buds are applying right now, which differs from `noise` only under Auto.
    var effectiveNoise: BudsSnapshot.Noise

    var gameMode: Bool { didSet { onEdit(gameMode != oldValue) { await self.applyFeature(.gameMode, self.gameMode) } } }
    var autoPlayPause: Bool { didSet { onEdit(autoPlayPause != oldValue) { await self.applyFeature(.autoPlayPause, self.autoPlayPause) } } }
    var dualConnect: Bool { didSet { onEdit(dualConnect != oldValue) { await self.applyFeature(.dualConnection, self.dualConnect) } } }
    var hosts: [BudsSnapshot.Host]
    var eq: EQChoice { didSet { onEdit(eq != oldValue) { await self.applyEQ() } } }
    /// The six gains of the active custom curve, −6…+6 — the range the device enforces.
    var gains = [0, 0, 0, 0, 0, 0] { didSet { onEdit(gains != oldValue) { await self.applyGains() } } }
    var bassOn: Bool { didSet { onEdit(bassOn != oldValue) { await self.applyFeature(.bassWave, self.bassOn) } } }
    var bass: Int { didSet { onEdit(bass != oldValue) { await self.applyBass() } } }
    /// BassWave's own range, read from `0124` rather than assumed to be −10…+10.
    var bassRange: ClosedRange<Int> = -10...10

    init(snapshot: BudsSnapshot, link: Link = .ready, lastSeen: Date? = nil, store: ProfileStore = .none) {
        // Nothing saved yet means this is the first run of this build: start from the factory table, and let
        // the first read replace it with whatever the buds actually do.
        let saved = store.load()
        let library = saved.isEmpty ? BudsSnapshot.profiles : saved
        self.store = store
        self.libraryIsStandIn = saved.isEmpty

        self.snapshot = snapshot
        self.link = link
        self.lastSeen = lastSeen
        self.profiles = library
        self.leftProfileID = library.first?.id ?? UUID()
        self.rightProfileID = library.last?.id ?? UUID()
        self.gameMode = snapshot.gameMode
        self.autoPlayPause = snapshot.autoPlayPause
        self.dualConnect = snapshot.multipoint
        self.hosts = snapshot.hosts
        self.eq = snapshot.eq
        self.bassOn = snapshot.bassOn
        self.bass = snapshot.bass
        self.noise = snapshot.noise
        self.effectiveNoise = snapshot.noise
    }

    /// True until a gesture read has replaced the stand-in library: the fixtures are the factory table, so
    /// the first real read wins over them. Once it does, the library is the user's and is only matched.
    var libraryIsStandIn = true

    /// True while the model is being filled from the buds, so a push does not bounce back as a write.
    var isFilling = false

    /// A user edit: write it only when the link is live and the change did not come from the buds.
    private func onEdit(_ changed: Bool, _ work: @escaping () async -> Void) {
        guard !isFilling, changed, isLive else { return }
        Task { await work() }
    }

    var connectedHosts: [BudsSnapshot.Host] {
        hosts.filter(\.isConnected)
    }

    /// New profiles get an incremental Custom N name; the user can rename them.
    private var nextCustomNumber = 1

    /// Changing an action in the library writes it out if a bud is running that profile. The device takes
    /// the whole table, so one write covers both sides when they share a profile.
    func setAction(_ action: BudsSnapshot.Action, for gesture: BudsSnapshot.Gesture, in profile: GestureProfile.ID) {
        guard
            let index = profiles.firstIndex(where: { $0.id == profile }),
            let step = profiles[index].steps.firstIndex(where: { $0.gesture == gesture }),
            profiles[index].steps[step].action != action
        else { return }
        profiles[index].steps[step].action = action
        if leftProfileID == profile {
            Task { await applyGestures(side: 1) }
        } else if rightProfileID == profile {
            Task { await applyGestures(side: 2) }
        }
    }

    /// A new profile starts from the rows the right bud is running, not from a table of our own.
    func addProfile() {
        let current = profiles.first { $0.id == rightProfileID }?.steps.map(\.action) ?? BudsSnapshot.rightActions
        _ = addProfile(named: String(localized: "Custom \(nextCustomNumber)"), actions: current)
        nextCustomNumber += 1
    }

    /// Appends and returns, so a read can point a bud at rows the library did not have.
    @discardableResult
    func addProfile(named name: String, actions: [BudsSnapshot.Action]) -> GestureProfile {
        let profile = GestureProfile(name: name, actions: actions)
        profiles.append(profile)
        return profile
    }

    /// Deleting the profile a bud is using falls back to the first one left.
    /// The last profile stays so the library and both pickers always have one.
    func delete(_ profile: GestureProfile) {
        guard profiles.count > 1 else { return }
        profiles.removeAll { $0.id == profile.id }
        guard let first = profiles.first?.id else { return }
        if leftProfileID == profile.id { leftProfileID = first }
        if rightProfileID == profile.id { rightProfileID = first }
    }
}
