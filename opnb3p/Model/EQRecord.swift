import Foundation

/// One custom equaliser curve as the device stores it: a name and six gains at fixed band centres.
///
/// The bands are not free: the DSP only applies a gain whose frequency is exactly one of the six centres,
/// so a record carries six values in that order and nothing else.
struct EQRecord: Equatable, Sendable, Identifiable {
    /// The six centres `0x0122` reports and `0x0418` writes, in order.
    static let frequencies = [62, 250, 1000, 4000, 8000, 16000]

    var eqId: UInt8
    var name: String
    /// Gains in dB, one per centre, −6…+6.
    var gains: [Int]

    var id: UInt8 { eqId }

    /// What `0x0418` is asked to do. This firmware acts on these two and acks the rest.
    enum Action: UInt8 {
        /// The device assigns the id and makes the new record active.
        case create = 0x01
        /// Update an existing record, and select it — the only way to make a custom curve active.
        case update = 0x02
    }

    /// The `0x0418` payload.
    func payload(_ action: Action) -> [UInt8] {
        let name = Array(self.name.utf8.prefix(32))
        // The range travels with the record: −6 and +6, one byte each.
        var out: [UInt8] = [action.rawValue, 0xFA, 0x06, eqId, UInt8(name.count)] + name
        out.append(UInt8(EQRecord.frequencies.count))
        for (index, frequency) in EQRecord.frequencies.enumerated() {
            let gain = Int8(clamping: max(-6, min(6, gains[index])))
            out += [UInt8(frequency & 0xFF), UInt8(frequency >> 8), UInt8(bitPattern: gain)]
        }
        return out
    }
}
