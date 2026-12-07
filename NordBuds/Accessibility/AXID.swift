import Foundation

/// Stable accessibility identifiers for every control an agent or a UI test drives.
///
/// One place, so a selector written in `make ui`/`axctl` and a selector written in a
/// future UI test cannot drift. Rules: lowercase, dot-separated `area.control`; append
/// `.index` only where several copies share a control. Never reuse a name for a
/// different control, and never rename one without updating the tooling that uses it.
///
/// `accessibilityIdentifier` is for automation; `accessibilityLabel` is what VoiceOver
/// reads. They stay separate on purpose — a good label is a sentence, a good identifier
/// is a path.
enum AXID {
    // Window chrome
    static let findMyBuds = "toolbar.find-my-buds"

    // Link
    /// Not the same thing twice: the link notices which need a decision.
    static let retry = "link.retry"
    static let linkNotice = "link.notice"

    // Overview
    static let leftProfile = "overview.profile.left"
    static let rightProfile = "overview.profile.right"

    // Connection
    static let dualConnection = "connection.dual"
    static let addDevice = "connection.add-device"

    static func hostMenu(_ index: Int) -> String {
        "connection.host.\(index).menu"
    }

    // Sound
    static let noiseControl = "sound.noise-control"
    static let gameMode = "sound.game-mode"
    static let autoPlayPause = "sound.auto-play-pause"
    static let bassWave = "sound.basswave"
    static let bassWaveLevel = "sound.basswave.level"
    static let eqPreset = "sound.eq-preset"

    static func eqBand(_ index: Int) -> String {
        "sound.eq.band.\(index)"
    }

    // Gestures
    static let addProfile = "gestures.add-profile"

    static func profileName(_ index: Int) -> String {
        "gestures.profile.\(index).name"
    }

    static func profileDelete(_ index: Int) -> String {
        "gestures.profile.\(index).delete"
    }

    static func gestureAction(_ index: Int, _ gesture: BudsSnapshot.Gesture) -> String {
        "gestures.profile.\(index).step.\(slug(gesture.rawValue))"
    }

    /// "Super-long press" → "super-long-press": enum names, not prose.
    private static func slug(_ raw: String) -> String {
        raw.lowercased()
            .replacingOccurrences(of: " / ", with: "-")
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: " ", with: "-")
    }
}
