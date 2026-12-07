import Foundation

/// One entry in the equaliser menu: a built-in preset or a custom record the buds hold.
///
/// The firmware's id space is one range: 3–6 are built-in presets, and 7 and up are custom records. The
/// app lists them together because that is how the device reports the active one — `010f` answers with
/// the id, whichever kind it is.
struct EQChoice: Hashable, Identifiable, Sendable {
    var id: UInt8
    var name: String

    /// The three presets this unit offers. Ids 0–2 sound identical to Balanced, so they are not shown;
    /// 6 is the curve game mode forces, not something a person picks.
    static let builtin: [EQChoice] = [
        EQChoice(id: 3, name: String(localized: "Balanced")),
        EQChoice(id: 4, name: String(localized: "Clear Vocals")),
        EQChoice(id: 5, name: String(localized: "Bass")),
    ]

    var isCustom: Bool { id >= 7 }

    /// Records are named by the user, so two can share a name. The id is the only thing that tells them
    /// apart, and two identical menu rows would be a trap.
    static func distinguishing(_ records: [EQRecord]) -> [EQChoice] {
        var seen: [String: Int] = [:]
        return records.map { record in
            let count = (seen[record.name] ?? 0) + 1
            seen[record.name] = count
            let name = count == 1 ? record.name : "\(record.name) (\(record.eqId))"
            return EQChoice(id: record.eqId, name: name)
        }
    }
}
