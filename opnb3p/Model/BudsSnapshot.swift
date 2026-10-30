import Foundation

/// One measured read of the device: what the link reports, before any edit.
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

    /// The 17 actions the fw155 handler table dispatches.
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
        var id: String { mac }
        var name: String
        var mac: String
        var symbol: String
        var isConnected: Bool
        var thisDevice: Bool
        var playing: Bool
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
