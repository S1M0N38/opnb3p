import Foundation

/// One entry in the equaliser menu: a built-in preset, or the single custom curve this app edits.
///
/// The device's id space is one range — 3–6 are presets, 7 and up are custom records — but the app offers
/// exactly one custom slot. A custom curve someone created in another app is not shown separately: the
/// first stored record *is* the app's custom curve, and the app never creates a second one.
struct EQChoice: Hashable, Identifiable, Sendable {
    /// `0` for the custom entry before a record exists on the device.
    var id: UInt8
    var name: String
    var isCustom: Bool

    /// The three presets this unit offers. Ids 0–2 sound identical to Balanced, so they are not shown;
    /// 6 is the curve game mode forces, not something a person picks.
    static let builtin: [EQChoice] = [
        EQChoice(id: 3, name: String(localized: "Balanced"), isCustom: false),
        EQChoice(id: 4, name: String(localized: "Clear Vocals"), isCustom: false),
        EQChoice(id: 5, name: String(localized: "Bass"), isCustom: false),
    ]

    /// The one custom entry, pointing at the stored record when there is one.
    static func custom(_ record: EQRecord?) -> EQChoice {
        EQChoice(id: record?.eqId ?? 0, name: String(localized: "Custom"), isCustom: true)
    }
}
