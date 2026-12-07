import Foundation
import Testing
@testable import NordBuds

/// The frame codec against bytes the real buds sent, not against bytes we invented.
///
/// Every vector below is copied from a capture on `0x064414`.
struct FrameTests {
    /// The capability reply, verbatim: `0100` answered with status + a 6-byte bitmap.
    @Test func decodesTheCapabilityReply() throws {
        let frame = try #require(Frame.decode(hex("aa 0e 00 00 00 81 01 07 00 00 ff 27 52 ee c7 14")))
        #expect(frame.cmd == 0x8100)
        #expect(frame.request == 0x0100)
        #expect(frame.seq == 0x01)
        #expect(frame.isReply)
        #expect(frame.payload == [0x00, 0xFF, 0x27, 0x52, 0xEE, 0xC7, 0x14])
    }

    @Test func encodesTheCapabilityQuery() throws {
        let frame = Frame(cmd: 0x0100, seq: 0x01)
        #expect(frame.bytes == hex("aa 07 00 00 00 01 01 00 00"))
    }

    /// Nine bytes, no payload: the shape of most write acks. A decoder that wanted ten would
    /// report silence for a write that succeeded.
    @Test func decodesAnEmptyFrame() throws {
        let frame = try #require(Frame.decode(hex("aa 07 00 00 00 01 01 00 00")))
        #expect(frame.cmd == 0x0100)
        #expect(frame.seq == 0x01)
        #expect(frame.payload.isEmpty)
    }

    @Test func roundTripsEveryShapeOfFrame() throws {
        let frames = [
            Frame(cmd: 0x0404, seq: 0x12, payload: [0x01, 0x01, 0x10]),
            Frame(cmd: 0x0401, seq: 0x02, payload: Array(0..<41).map { UInt8($0) }),
            Frame(slice: .first, fsn: 0, cmd: 0x0302, seq: 0x3D, payload: []),
        ]
        for frame in frames {
            #expect(Frame.decode(frame.bytes) == frame)
        }
    }

    /// A body over 127 bytes needs a two-byte LEN, which is where the LEB128 encoder earns its place.
    @Test func encodesATwoByteLength() throws {
        let frame = Frame(cmd: 0x0401, seq: 0x09, payload: Array(repeating: 0xA5, count: 651))
        #expect(Frame.leb(658) == [0x92, 0x05])
        #expect(frame.bytes[0] == 0xAA)
        #expect(Array(frame.bytes[1...2]) == [0x92, 0x05])
        #expect(Frame.decode(frame.bytes) == frame)
    }

    /// Measured on `0x0114`: the firmware writes a PAYLEN one byte short and still sends both
    /// payload bytes. Trusting PAYLEN drops the reply and looks exactly like silence.
    @Test func keepsTrailingBytesWhenPaylenIsShort() throws {
        let frame = try #require(Frame.decode(hex("aa 09 00 00 14 81 21 01 00 aa bb")))
        #expect(frame.cmd == 0x8114)
        #expect(frame.payload == [0xAA, 0xBB])
    }

    @Test func refusesFramesThatCannotBeFrames() {
        #expect(Frame.decode([]) == nil)
        #expect(Frame.decode(hex("aa 07 00 00 00 01 01 00")) == nil, "8 bytes is too short")
        #expect(Frame.decode(hex("55 07 00 00 00 01 01 00 00")) == nil, "wrong start byte")
        #expect(Frame.decode(hex("aa 07 00 01 00 01 01 00 00")) == nil, "reserved byte must be 0")
        #expect(Frame.decode(hex("aa 09 00 00 00 01 01 05 00 aa")) == nil, "claims more than it carries")
    }

    @Test func encodesLengthAsLeb128() {
        #expect(Frame.leb(0) == [0x00])
        #expect(Frame.leb(127) == [0x7F])
        #expect(Frame.leb(128) == [0x80, 0x01])
        #expect(Frame.leb(657) == [0x91, 0x05])
    }
}

private func hex(_ text: String) -> [UInt8] {
    let clean = text.replacingOccurrences(of: " ", with: "")
    var out: [UInt8] = []
    var index = clean.startIndex
    while index < clean.endIndex, let next = clean.index(index, offsetBy: 2, limitedBy: clean.endIndex) {
        out.append(UInt8(clean[index..<next], radix: 16) ?? 0)
        index = next
    }
    return out
}
