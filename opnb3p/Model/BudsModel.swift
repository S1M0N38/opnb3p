import Foundation
import Observation

/// The editable state of one connected pair.
///
/// `snapshot` is what the link reported and stays read-only until CoreBluetooth
/// can write it back; everything else is what the UI is editing. Nothing here
/// reaches the device yet.
@Observable
final class BudsModel {
    /// The presets `0x0406` accepts. Ids 0–2 are aliases of Balanced on this firmware — which is why
    /// the app never offers them — and 7 is the single custom slot, selected by writing its record
    /// rather than by the preset command. Anything above 7 is acked and ignored.
    enum EQPreset: String, CaseIterable, Identifiable {
        case balanced = "Balanced"
        case clearVocals = "Clear Vocals"
        case bass = "Bass"
        case custom = "Custom"

        var id: String { rawValue }

        var preset: UInt8 {
            switch self {
            case .balanced: 3
            case .clearVocals: 4
            case .bass: 5
            case .custom: 7
            }
        }

        init?(id: UInt8) {
            switch id {
            case 3: self = .balanced
            case 4: self = .clearVocals
            case 5: self = .bass
            case 7: self = .custom
            default: return nil
            }
        }
    }

    /// The six bands the firmware applies, and the only six it accepts.
    static let bands = ["62 Hz", "250 Hz", "1 kHz", "4 kHz", "8 kHz", "16 kHz"]

    /// The transport. The model owns it so the views never touch CoreBluetooth.
    let device = BluetoothLink()

    /// What the buds last reported. Written only by `BudsSession`; the sections read it.
    var snapshot: BudsSnapshot

    var profiles: [GestureProfile]
    var leftProfileID: GestureProfile.ID { didSet { onEdit(leftProfileID != oldValue) { await self.applyGestures(side: 1) } } }
    var rightProfileID: GestureProfile.ID { didSet { onEdit(rightProfileID != oldValue) { await self.applyGestures(side: 2) } } }
    var ringing = false { didSet { onEdit(ringing != oldValue) { await self.applyRing() } } }
    var link: Link
    /// When the readings below were last true. Without it a cold open cannot tell
    /// "no buds" from "buds asleep since lunch".
    var lastSeen: Date?
    /// The mode the app believes is in force. Reads answer with the *effect* — with Auto engaged they
    /// report the level it chose — so this is corrected by pushes, never guessed from a read alone.
    var noise: BudsSnapshot.Noise { didSet { onEdit(noise != oldValue) { await self.applyNoise() } } }
    /// What the buds are applying right now, which differs from `noise` only under Auto.
    var effectiveNoise: BudsSnapshot.Noise

    var gameMode: Bool { didSet { onEdit(gameMode != oldValue) { await self.applyFeature(.gameMode, self.gameMode) } } }
    var autoPlayPause: Bool { didSet { onEdit(autoPlayPause != oldValue) { await self.applyFeature(.autoPlayPause, self.autoPlayPause) } } }
    var dualConnect: Bool { didSet { onEdit(dualConnect != oldValue) { await self.applyFeature(.dualConnection, self.dualConnect) } } }
    var hosts: [BudsSnapshot.Host]
    var eqPreset: EQPreset { didSet { onEdit(eqPreset != oldValue) { await self.applyPreset() } } }
    var gains = [6, 0, -5, 0, 0, 0]
    var bassOn: Bool { didSet { onEdit(bassOn != oldValue) { await self.applyFeature(.bassWave, self.bassOn) } } }
    var bass: Int { didSet { onEdit(bass != oldValue) { await self.applyBass() } } }
    /// BassWave's own range, read from `0124` rather than assumed to be −10…+10.
    var bassRange: ClosedRange<Int> = -10...10

    init(snapshot: BudsSnapshot, link: Link = .ready, lastSeen: Date? = nil) {
        let library = BudsSnapshot.profiles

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
        self.eqPreset = snapshot.eq
        self.bassOn = snapshot.bassOn
        self.bass = snapshot.bass
        self.noise = snapshot.noise
        self.effectiveNoise = snapshot.noise
    }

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

    /// Frees the link but keeps the pairing record.
    func disconnect(_ host: BudsSnapshot.Host) {
        guard let index = hosts.firstIndex(where: { $0.id == host.id }) else { return }
        hosts[index].isConnected = false
        hosts[index].playing = false
    }

    /// Deletes the buds' pairing record and link key.
    func forget(_ host: BudsSnapshot.Host) {
        hosts.removeAll { $0.id == host.id }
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
        profiles.append(GestureProfile(name: String(localized: "Custom \(nextCustomNumber)"), actions: current))
        nextCustomNumber += 1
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
