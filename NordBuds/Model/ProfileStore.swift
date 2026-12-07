import Foundation

/// The gesture library, kept on disk.
///
/// The buds hold the table that is actually in force; the library is the user's — their names and the
/// profiles they are not running — so it has nowhere to live but here. One JSON file, rewritten whole on
/// every change: a few hundred bytes, nothing to merge, and losing it costs a re-read from the buds.
///
/// `.none` is for previews and tests: it reads nothing and writes nothing, so a preview cannot overwrite
/// the library someone has been building.
struct ProfileStore: Sendable {
    /// `nil` keeps the library in memory only.
    var url: URL?

    static let none = ProfileStore(url: nil)

    static let live = ProfileStore(
        url: URL.applicationSupportDirectory
            .appending(path: "NordBuds", directoryHint: .isDirectory)
            .appending(path: "profiles.json")
    )

    /// Names and action codes, nothing else: the five rows are positional, and the identity a profile has
    /// in the app is only a handle for the session.
    private struct Stored: Codable {
        var name: String
        var codes: [UInt8]
    }

    func load() -> [GestureProfile] {
        guard let url, let data = try? Data(contentsOf: url) else { return [] }
        guard let stored = try? JSONDecoder().decode([Stored].self, from: data) else {
            linkLog("profiles: \(url.lastPathComponent) is unreadable, starting empty")
            return []
        }
        return stored.compactMap { entry in
            // A code the firmware no longer explains drops the profile rather than silently becoming
            // some other action.
            let actions = entry.codes.compactMap { BudsSnapshot.Action(code: $0) }
            guard actions.count == BudsSnapshot.Gesture.allCases.count else { return nil }
            return GestureProfile(name: entry.name, actions: actions)
        }
    }

    func save(_ profiles: [GestureProfile]) {
        guard let url else { return }
        let stored = profiles.map { Stored(name: $0.name, codes: $0.steps.map(\.action.code)) }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(stored).write(to: url, options: .atomic)
        } catch {
            linkLog("profiles: save failed — \(error.localizedDescription)")
        }
    }
}
