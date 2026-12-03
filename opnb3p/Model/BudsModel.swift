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
    var leftProfileID: GestureProfile.ID
    var rightProfileID: GestureProfile.ID
    var ringing = false
    var link: Link
    /// When the readings below were last true. Without it a cold open cannot tell
    /// "no buds" from "buds asleep since lunch".
    var lastSeen: Date?
    /// The mode the app believes is in force. Reads answer with the *effect* — with Auto engaged they
    /// report the level it chose — so this is corrected by pushes, never guessed from a read alone.
    var noise: BudsSnapshot.Noise
    /// What the buds are applying right now, which differs from `noise` only under Auto.
    var effectiveNoise: BudsSnapshot.Noise

    var gameMode: Bool
    var autoPlayPause: Bool
    var dualConnect: Bool
    var hosts: [BudsSnapshot.Host]
    var eqPreset: EQPreset
    var gains = [6, 0, -5, 0, 0, 0]
    var bassOn: Bool
    var bass: Int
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
