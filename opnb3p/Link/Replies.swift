import Foundation

/// Reply payloads turned into values the model can hold. The status byte is already stripped.
///
/// Every parser here was written against a capture recorded in `docs/wire.md`, and the tests feed it
/// that capture rather than a fixture of our own making.
enum Replies {
    struct Battery: Equatable {
        var percent: Int
        var charging: Bool
    }

    struct Row: Equatable {
        var side: UInt8
        var action: UInt8
        var function: UInt8
    }

    static func battery(_ bytes: [UInt8]) -> [UInt8: Battery] {
        pairs(bytes).reduce(into: [:]) { out, pair in
            out[pair.id] = Battery(percent: Int(pair.value & 0x7F), charging: pair.value & 0x80 != 0)
        }
    }

    /// `bit0` out of the box · `bit1` in ear · `bit2` lid open · `bit3` safe-listen reminder.
    static func wear(_ bytes: [UInt8]) -> [UInt8: UInt8] {
        pairs(bytes).reduce(into: [:]) { out, pair in out[pair.id] = pair.value }
    }

    static func features(_ bytes: [UInt8]) -> [UInt8: Bool] {
        pairs(bytes).reduce(into: [:]) { out, pair in out[pair.id] = pair.value != 0 }
    }

    /// `010c 01 01` answers `01 01 <mask>`: the selector echoed back, then the mask in force.
    static func noise(_ bytes: [UInt8]) -> BudsSnapshot.Noise? {
        guard bytes.count >= 3 else { return nil }
        return BudsSnapshot.Noise(mask: bytes[2])
    }

    /// `010f` answers with the active id: 3–6 for a built-in preset, 7 and up for a custom record.
    static func eqId(_ bytes: [UInt8]) -> UInt8? {
        bytes.first
    }

    /// `0124` and its `0508` push: `<min i8> <max i8> <current i8>`.
    static func bass(_ bytes: [UInt8]) -> (range: ClosedRange<Int>, value: Int)? {
        guard bytes.count >= 3 else { return nil }
        let low = Int(Int8(bitPattern: bytes[0])), high = Int(Int8(bitPattern: bytes[1]))
        guard low < high else { return nil }
        return (low...high, Int(Int8(bitPattern: bytes[2])))
    }

    /// `0108`: a count, then `side · group · action · function` per row. The group byte is always 1.
    static func gestures(_ bytes: [UInt8]) -> [Row] {
        guard let count = bytes.first else { return [] }
        return (0..<Int(count)).compactMap { row in
            let base = 1 + row * 4
            guard bytes.count >= base + 4 else { return nil }
            return Row(side: bytes[base], action: bytes[base + 2], function: bytes[base + 3])
        }
    }

    /// `0105`: a count byte, then `device,field,value,` triples as ASCII text.
    static func versions(_ bytes: [UInt8]) -> [[Int]] {
        let text = String(decoding: bytes.dropFirst(), as: UTF8.self)
        let numbers = text.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        return stride(from: 0, to: numbers.count - 2, by: 3).map { Array(numbers[$0...($0 + 2)]) }
    }

    /// `0112` and its `0204 06` push: `count` then `mac 6B · len · state · flags · nameLen · name`.
    static func hosts(_ bytes: [UInt8]) -> [BudsSnapshot.Host] {
        guard let count = bytes.first else { return [] }
        var out: [BudsSnapshot.Host] = []
        var cursor = 1
        for _ in 0..<Int(count) {
            guard bytes.count >= cursor + 9 else { break }
            let mac = bytes[cursor..<(cursor + 6)].map { String(format: "%02X", $0) }.joined(separator: ":")
            let length = Int(bytes[cursor + 6])
            let state = bytes[cursor + 7]
            let flags = bytes[cursor + 8]
            let nameLength = Int(bytes[cursor + 9])
            let nameStart = cursor + 10
            guard length >= 3, bytes.count >= nameStart + nameLength else { break }
            let name = String(decoding: bytes[nameStart..<(nameStart + nameLength)].prefix { $0 != 0 }, as: UTF8.self)
            out.append(
                BudsSnapshot.Host(
                    mac: mac,
                    name: name,
                    isConnected: state == 2,
                    thisDevice: flags & 0x01 != 0,
                    playing: flags & 0x04 != 0
                )
            )
            cursor = nameStart + length - 3
        }
        return out
    }

    /// `0122`: `count` then per record `action | min i8 | max i8 | eqId | nameLen | name | bandCount |
    /// (freq LE16, dB i8)×n`. Gains are placed by frequency, so the six centres come back in the app's order
    /// even if the device stores them differently.
    static func eqRecords(_ bytes: [UInt8]) -> [EQRecord] {
        guard let count = bytes.first else { return [] }
        var out: [EQRecord] = []
        var cursor = 1
        for _ in 0..<Int(count) {
            guard bytes.count >= cursor + 5 else { break }
            let eqId = bytes[cursor + 3]
            let nameLength = Int(bytes[cursor + 4])
            let nameStart = cursor + 5
            guard bytes.count >= nameStart + nameLength + 1 else { break }
            let name = String(decoding: bytes[nameStart..<(nameStart + nameLength)].prefix { $0 != 0 }, as: UTF8.self)
            let bandCount = Int(bytes[nameStart + nameLength])
            let bandsStart = nameStart + nameLength + 1
            guard bytes.count >= bandsStart + bandCount * 3 else { break }
            var gains = Array(repeating: 0, count: EQRecord.frequencies.count)
            for band in 0..<bandCount {
                let base = bandsStart + band * 3
                let frequency = Int(bytes[base]) | Int(bytes[base + 1]) << 8
                let gain = Int(Int8(bitPattern: bytes[base + 2]))
                if let index = EQRecord.frequencies.firstIndex(of: frequency) {
                    gains[index] = gain
                }
            }
            out.append(EQRecord(eqId: eqId, name: name, gains: gains))
            cursor = bandsStart + bandCount * 3
        }
        return out
    }

    /// The `count (id, value)…` shape shared by battery, wear and feature replies.
    private static func pairs(_ bytes: [UInt8]) -> [(id: UInt8, value: UInt8)] {
        guard let count = bytes.first else { return [] }
        return (0..<Int(count)).compactMap { index in
            let base = 1 + index * 2
            guard bytes.count >= base + 2 else { return nil }
            return (bytes[base], bytes[base + 1])
        }
    }
}
