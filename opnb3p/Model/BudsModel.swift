import Foundation
import Observation

/// The editable state of one connected pair.
///
/// `snapshot` is what the link reported and stays read-only until CoreBluetooth
/// can write it back; everything else is what the UI is editing. Nothing here
/// reaches the device yet.
@Observable
final class BudsModel {
    /// How the link stands, in the states the device actually produces.
    ///
    /// Every case here was observed while building the `buds` CLI. "Asleep in case"
    /// is not one of them: the buds do not connect with the lid shut, so it is
    /// `notFound` plus a last-known reading that says they are docked — which is why
    /// `notice` needs both. `busy` is the phone owning the vendor channel, which the
    /// firmware answers with silence rather than a refusal.
    enum Link: Equatable, Sendable {
        case idle, connecting, ready
        case notFound, busy, bluetoothOff, permissionDenied, linkLost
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

    /// The five states the firmware accepts, as the one list a person chooses from.
    /// Off and Transparency are modes of their own; the three levels exist only
    /// under cancellation, which is the split `noiseMode` + `noiseLevel` keep for
    /// the wire.
    enum Noise: String, CaseIterable, Identifiable {
        case off = "Off"
        case transparency = "Transparency"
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

    private(set) var snapshot: BudsSnapshot

    var profiles: [GestureProfile]
    var leftProfileID: GestureProfile.ID
    var rightProfileID: GestureProfile.ID
    var ringing = false
    var link: Link
    /// When the readings below were last true. Without it a cold open cannot tell
    /// "no buds" from "buds asleep since lunch".
    var lastSeen: Date?
    var noiseMode: NoiseMode
    var noiseLevel: NoiseLevel

    /// One control, five states, both directions kept consistent with the wire split.
    var noise: Noise {
        get {
            switch noiseMode {
            case .off: .off
            case .transparency: .transparency
            case .cancellation:
                switch noiseLevel {
                case .low: .low
                case .medium: .medium
                case .deep: .deep
                }
            }
        }
        set {
            switch newValue {
            case .off: (noiseMode, noiseLevel) = (.off, .deep)
            case .transparency: (noiseMode, noiseLevel) = (.transparency, .deep)
            case .low: (noiseMode, noiseLevel) = (.cancellation, .low)
            case .medium: (noiseMode, noiseLevel) = (.cancellation, .medium)
            case .deep: (noiseMode, noiseLevel) = (.cancellation, .deep)
            }
        }
    }
    var gameMode: Bool
    var autoPlayPause: Bool
    var dualConnect: Bool
    var hosts: [BudsSnapshot.Host]
    var eqPreset: EQPreset
    var gains = [6, 0, -5, 0, 0, 0]
    var bassOn: Bool
    var bass: Int

    init(snapshot: BudsSnapshot, link: Link = .ready, lastSeen: Date? = nil) {
        let library = BudsSnapshot.profiles

        self.snapshot = snapshot
        self.link = link
        self.lastSeen = lastSeen
        self.profiles = library
        self.leftProfileID = library[0].id
        self.rightProfileID = library[0].id
        self.gameMode = snapshot.gameMode
        self.autoPlayPause = snapshot.autoPlayPause
        self.dualConnect = snapshot.multipoint
        self.hosts = snapshot.hosts
        self.eqPreset = EQPreset(rawValue: snapshot.eq) ?? .balanced
        self.bassOn = snapshot.bass != 0
        self.bass = snapshot.bass

        switch snapshot.noise {
        case .off:
            self.noiseMode = .off
            self.noiseLevel = .deep
        case .transparency:
            self.noiseMode = .transparency
            self.noiseLevel = .deep
        case .low:
            self.noiseMode = .cancellation
            self.noiseLevel = .low
        case .medium:
            self.noiseMode = .cancellation
            self.noiseLevel = .medium
        case .deep:
            self.noiseMode = .cancellation
            self.noiseLevel = .deep
        }
    }

    var connectedHosts: [BudsSnapshot.Host] {
        hosts.filter(\.isConnected)
    }

    /// Everything that writes to the buds needs a live link; reads fall back to the
    /// last-known snapshot.
    var isLive: Bool { link == .ready }

    /// The line at the top of the window, or nil while the link is live.
    var notice: String? {
        let reason: String
        switch link {
        case .ready: return nil
        case .connecting: reason = "Connecting…"
        case .idle: reason = "Not connected"
        case .notFound: reason = snapshot.caseState.lidOpen ? "Buds not found" : "Asleep in case"
        case .busy: reason = "Phone has the buds"
        case .bluetoothOff: reason = "Bluetooth is off"
        case .permissionDenied: reason = "Bluetooth permission needed"
        case .linkLost: reason = "Connection lost"
        }
        guard let lastSeen else { return reason }
        return "\(reason) · last seen \(lastSeen.formatted(date: .omitted, time: .shortened))"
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

    func addProfile() {
        profiles.append(
            GestureProfile(
                name: "Custom \(nextCustomNumber)",
                actions: BudsSnapshot.factoryActions
            )
        )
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
