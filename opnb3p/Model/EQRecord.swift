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

    /// A record with no name is not something the app offers.
    var isUsable: Bool { !name.isEmpty && gains.count == EQRecord.frequencies.count }

    /// The `0x0418` payload. `action` is 1 to create (the device assigns the id) and 2 to update and
    /// select an existing record — the two values this firmware acts on.
    func payload(action: UInt8) -> [UInt8] {
        let name = Array(self.name.utf8.prefix(32))
        var out: [UInt8] = [action, 0xFA, 0x06, eqId, UInt8(name.count)] + name
        out.append(UInt8(EQRecord.frequencies.count))
        for (index, frequency) in EQRecord.frequencies.enumerated() {
            let gain = Int8(clamping: max(-6, min(6, gains[index])))
            out += [UInt8(frequency & 0xFF), UInt8(frequency >> 8), UInt8(bitPattern: gain)]
        }
        return out
    }
}
