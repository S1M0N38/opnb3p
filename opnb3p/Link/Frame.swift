import Foundation

/// One OPO v1 frame: `AA <LEN:LEB128> <SLICE> 00 [FSN] <CMD LE16> <SEQ> <PAYLEN LE16> <PAYLOAD>`.
///
/// `SLICE` comes *before* the reserved zero. Whole messages encode as `00 00`, so a decoder with
/// those two swapped looks correct until the first sliced message arrives.
///
/// Nothing here slices on the way out: the largest command this app sends is a 41-byte gesture
/// table and the negotiated budget was 512 B, so splitting would be code no traffic exercises.
struct Frame: Equatable, Sendable {
    enum Slice: UInt8, Sendable {
        case whole = 0, first, middle, last
    }

    var slice: Slice = .whole
    var fsn: UInt8 = 0
    var cmd: UInt16
    var seq: UInt8
    var payload: [UInt8] = []

    var bytes: [UInt8] {
        var body: [UInt8] = [slice.rawValue, 0]
        if slice != .whole { body.append(fsn) }
        body += [UInt8(cmd & 0xFF), UInt8(cmd >> 8), seq, UInt8(payload.count & 0xFF), UInt8(payload.count >> 8)]
        body += payload
        return [0xAA] + Frame.leb(body.count) + body
    }

    /// A reply is the request command with bit 15 set, echoing the request's sequence number.
    var isReply: Bool { cmd & 0x8000 != 0 }

    /// The command a reply answers, or the command itself for a push.
    var request: UInt16 { cmd & 0x7FFF }

    static func decode(_ bytes: [UInt8]) -> Frame? {
        // The smallest legal frame is `AA` + `LEN` + a 7-byte body = 9 bytes, no payload at all.
        // A decoder that demands ten silently drops every write ack.
        guard bytes.count >= 9, bytes[0] == 0xAA else { return nil }
        var index = 1, length = 0, shift = 0
        while index < bytes.count {
            let byte = bytes[index]
            index += 1
            length |= Int(byte & 0x7F) << shift
            if byte & 0x80 == 0 { break }
            shift += 7
        }
        guard bytes.count >= index + length else { return nil }
        let body = Array(bytes[index..<(index + length)])
        guard body.count >= 7, body[1] == 0, let slice = Slice(rawValue: body[0]) else { return nil }

        var cursor = 2, fsn: UInt8 = 0
        if slice != .whole {
            guard body.count >= 8 else { return nil }
            fsn = body[cursor]
            cursor += 1
        }
        guard body.count >= cursor + 5 else { return nil }
        let cmd = UInt16(body[cursor]) | UInt16(body[cursor + 1]) << 8
        let seq = body[cursor + 2]
        let claimed = Int(body[cursor + 3]) | Int(body[cursor + 4]) << 8
        cursor += 5
        // LEN is the frame boundary; PAYLEN is not always right. This firmware writes it a byte
        // short on some replies, so the payload runs to the end of LEN and PAYLEN only has to fit.
        guard body.count >= cursor + claimed else { return nil }
        return Frame(slice: slice, fsn: fsn, cmd: cmd, seq: seq, payload: Array(body[cursor...]))
    }

    static func leb(_ value: Int) -> [UInt8] {
        var value = value, out: [UInt8] = []
        repeat {
            var byte = UInt8(value & 0x7F)
            value >>= 7
            if value != 0 { byte |= 0x80 }
            out.append(byte)
        } while value != 0
        return out
    }
}
