import Foundation

/// Noise control, in the shape the firmware uses and in the shape a person picks.
///
/// Off and Transparency are modes of their own; the three levels exist only under
/// cancellation. `noiseMode` + `noiseLevel` keep that split for the wire, and
/// `noise` is the single control the UI offers.
extension BudsModel {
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
    enum Noise: String, CaseIterable, Identifiable {
        case off = "Off"
        case transparency = "Transparency"
        case low = "Low"
        case medium = "Medium"
        case deep = "Deep"

        var id: String { rawValue }
    }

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
}
