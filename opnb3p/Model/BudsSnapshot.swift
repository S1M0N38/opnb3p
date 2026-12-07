import Foundation

/// One measured read of the device: what the link reports, before any edit.
///
/// Every value here was measured on `0x064414`, fw `155.155.100`. The action list
/// is the fw155 handler table: bytes 0x01 through 0x11 plus none. Bytes at 0x12
/// and up store on the device but never dispatch, so they are deliberately absent.
struct BudsSnapshot: Sendable {
    /// The one model this app is for. Every value here was measured on it.
    static let product = "0x064414"

    /// From the `0109` bitfield: bit 1 is "in an ear", bit 0 "out of the box".
    enum Placement: String, Sendable {
        case inCase = "In case", outOfCase = "Out of case", inEar = "In ear"

        init(mask: UInt8) {
            if mask & 0x02 != 0 {
                self = .inEar
            } else if mask & 0x01 != 0 {
                self = .outOfCase
            } else {
                self = .inCase
            }
        }
    }

    /// The six masks this firmware accepts, named the way the phone app names them.
    ///
    /// `auto` is stored but never read back: a read answers with the level Auto chose, so only a
    /// `0204 03` push can tell Auto apart from that level.
    enum Noise: String, Sendable, CaseIterable, Identifiable {
        case off = "Off"
        case transparency = "Transparency"
        case low = "Low"
        case medium = "Medium"
        case high = "High"
        case auto = "Auto"

        var id: String { rawValue }

        var mask: UInt8 {
            switch self {
            case .off: 0x01
            case .transparency: 0x04
            case .low: 0x40
            case .medium: 0x20
            case .high: 0x10
            case .auto: 0x80
            }
        }

        init?(mask: UInt8) {
            guard let match = BudsSnapshot.Noise.allCases.first(where: { $0.mask == mask }) else { return nil }
            self = match
        }
    }

    enum Side: String, Sendable, CaseIterable {
        case left = "Left", right = "Right"
    }

    /// The gesture column of a `0108` row. There is no `slide` row on this unit: five gestures, not six.
    enum Gesture: String, Sendable, CaseIterable, Identifiable {
        case single = "Single tap"
        case double = "Double tap"
        case triple = "Triple tap"
        case hold = "Touch and hold"
        case longHold = "Super-long press"

        var id: String { rawValue }

        var code: UInt8 {
            switch self {
            case .single: 0x01
            case .double: 0x02
            case .triple: 0x03
            case .hold: 0x04
            case .longHold: 0x06
            }
        }

        init?(code: UInt8) {
            guard let match = BudsSnapshot.Gesture.allCases.first(where: { $0.code == code }) else { return nil }
            self = match
        }
    }

    /// The actions the fw155 handler table dispatches, with the bytes it dispatches them on.
    ///
    /// Bytes the firmware stores but never dispatches — Zen mode `12`, AI summary `19`, and the rest of
    /// the app's cloud-only entries — are deliberately absent: offering them would be a menu that does
    /// nothing.
    enum Action: String, Sendable, CaseIterable, Identifiable {
        case none = "None"
        case playPause = "Play/Pause"
        case assistant = "Voice assistant"
        case previous = "Previous track"
        case next = "Next track"
        case volume = "Volume"
        case noise = "Noise control"
        case switchTrack = "Switch track"
        case volumeUp = "Volume up"
        case volumeDown = "Volume down"
        case switchDevice = "Switch devices"
        case gameMode = "Game mode"
        case openMusic = "Open music"
        case declineCall = "Decline call"
        case answerCall = "Answer / end call"

        var id: String { rawValue }

        var code: UInt8 {
            switch self {
            case .none: 0x00
            case .playPause: 0x01
            case .assistant: 0x03
            case .previous: 0x05
            case .next: 0x06
            case .volume: 0x07
            case .noise: 0x08
            case .switchTrack: 0x0A
            case .volumeUp: 0x0B
            case .volumeDown: 0x0C
            case .switchDevice: 0x0D
            case .gameMode: 0x11
            case .openMusic: 0x16
            case .declineCall: 0x1C
            case .answerCall: 0x1D
            }
        }

        init?(code: UInt8) {
            guard let match = BudsSnapshot.Action.allCases.first(where: { $0.code == code }) else { return nil }
            self = match
        }
    }

    struct Bud: Sendable {
        var placement: Placement
        var battery: Int
        var charging: Bool
    }

    struct CaseState: Sendable {
        /// `nil` while no bud is docked: the case reports `00` then, which is "no reading", not empty.
        var battery: Int?
        var lidOpen: Bool
        var pluggedIn: Bool
    }

    /// One pairing record from `0112`. The firmware reports no device type here — every host on this
    /// unit has `flags` bit 0 or 0 — so there is no per-host glyph: the app would be inventing one.
    struct Host: Identifiable, Sendable {
        var id: String { mac }

        /// Six bytes for `040B`, or nil if the record's address is not a plain `AA:BB:…` MAC.
        var macBytes: [UInt8]? {
            let parts = mac.split(separator: ":")
            guard parts.count == 6 else { return nil }
            let bytes = parts.compactMap { UInt8($0, radix: 16) }
            return bytes.count == 6 ? bytes : nil
        }
        var mac: String
        var name: String
        var isConnected: Bool
        var thisDevice: Bool
        var playing: Bool
    }

    var firmware: String
    var left: Bud
    var right: Bud
    var caseState: CaseState
    var noise: Noise
    var eq: BudsModel.EQPreset
    var bass: Int
    var bassOn: Bool
    var multipoint: Bool
    var gameMode: Bool
    var autoPlayPause: Bool
    var hosts: [Host]
}
