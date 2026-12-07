import Foundation
import Testing
@testable import opnb3p

/// The parsers against the payloads the buds actually sent. Each vector is a capture, so a parser
/// that drifts from the wire fails here instead of showing wrong numbers in the app.
struct RepliesTests {
    @Test func readsBatteryAndTheChargingBit() {
        let readings = Replies.battery(hex("03 01 64 02 64 03 64"))
        #expect(readings[1] == .init(percent: 100, charging: false))
        #expect(readings[3] == .init(percent: 100, charging: false))
        let charging = Replies.battery(hex("02 01 e4 02 5a"))
        #expect(charging[1] == .init(percent: 100, charging: true))
        #expect(charging[2] == .init(percent: 90, charging: false))
    }

    @Test func readsWearAsRawMasks() {
        let wear = Replies.wear(hex("03 01 03 02 00 03 04"))
        #expect(wear[1] == 3, "out of the box and in an ear")
        #expect(wear[2] == 0, "docked")
        #expect(wear[3] == 4, "lid open")
    }

    @Test func readsTheNoiseMaskInForce() {
        #expect(Replies.noise(hex("01 01 01")) == .off)
        #expect(Replies.noise(hex("01 01 04")) == .transparency)
        #expect(Replies.noise(hex("01 01 40")) == .low)
        #expect(Replies.noise(hex("01 01 20")) == .medium)
        #expect(Replies.noise(hex("01 01 10")) == .high)
        #expect(Replies.noise(hex("01 01 80")) == .auto)
        #expect(Replies.noise(hex("01 01 02")) == nil)
    }

    @Test func readsFeatureSwitches() {
        let features = Replies.features(hex("09 04 01 06 00 0b 00 11 01 18 00 1a 01 1b 00 1d 01 21 01"))
        #expect(features == [0x04: true, 0x06: false, 0x0B: false, 0x11: true, 0x18: false, 0x1A: true, 0x1B: false, 0x1D: true, 0x21: true])
    }

    @Test func readsBassWaveRange() {
        let bass = Replies.bass(hex("f6 0a 00"))
        #expect(bass?.range == -10...10)
        #expect(bass?.value == 0)
        #expect(Replies.bass(hex("f6 0a 03"))?.value == 3)
    }

    @Test func readsTheActiveEqId() {
        #expect(Replies.eqId(hex("03")) == 3)
        #expect(Replies.eqId(hex("07")) == 7, "7 and up are custom records")
        #expect(Replies.eqId(hex("08")) == 8)
        #expect(Replies.eqId(hex("")) == nil)
    }

    /// The three records this unit held, verbatim: `desk` at id 7 and two `Custom1` at 8 and 9.
    @Test func readsTheCustomEqRecords() {
        let records = Replies.eqRecords(hex("""
            03
            00 fa 06 07 04 64 65 73 6b 06 3e 00 fc fa 00 02 e8 03 05 a0 0f 00 40 1f 00 80 3e 00
            00 fa 06 08 07 43 75 73 74 6f 6d 31 06 3e 00 06 fa 00 00 e8 03 05 a0 0f fd 40 1f 00 80 3e 00
            01 fa 06 09 07 43 75 73 74 6f 6d 31 06 3e 00 06 fa 00 00 e8 03 fb a0 0f 00 40 1f 00 80 3e 00
            """))
        #expect(records.count == 3)
        #expect(records.map(\.eqId) == [7, 8, 9])
        #expect(records.map(\.name) == ["desk", "Custom1", "Custom1"])
        #expect(records[0].gains == [-4, 2, 5, 0, 0, 0], "62 Hz, 250 Hz, 1 kHz, 4 kHz, 8 kHz, 16 kHz")
        #expect(records[2].gains == [6, 0, -5, 0, 0, 0])
    }

    /// The `0418` payload is the same record without the leading count, and what we write is what we read.
    @Test func writesTheRecordItRead() {
        let record = EQRecord(eqId: 7, name: "desk", gains: [-4, 2, 5, 0, 0, 0])
        let payload = record.payload(action: 0x02)
        #expect(payload.prefix(4) == [0x02, 0xFA, 0x06, 0x07], "action, −6, +6, eqId")
        #expect(payload[4] == 4, "nameLen")
        #expect(Replies.eqRecords([0x01] + payload) == [record])
    }

    @Test func clampsGainsToTheRangeTheDeviceEnforces() {
        let record = EQRecord(eqId: 7, name: "loud", gains: [-20, 20, 0, 0, 0, 0])
        let payload = record.payload(action: 0x01)
        let bands = Array(payload.suffix(18))
        #expect(bands[0...1] == [0x3E, 0x00], "62 Hz, little-endian")
        #expect(bands[2] == 0xFA, "−6 dB, clamped from −20")
        #expect(Replies.eqRecords([0x01] + payload).first?.gains == [-6, 6, 0, 0, 0, 0])
    }

    /// `0108` on this unit: ten rows, right bud first, the left bud with no single tap.
    @Test func readsTheGestureTable() {
        let rows = Replies.gestures(hex("""
            0a 02 01 01 01  02 01 02 06  02 01 03 05  02 01 04 03  02 01 06 00
               01 01 01 00  01 01 02 06  01 01 03 05  01 01 04 08  01 01 06 00
            """))
        #expect(rows.count == 10)
        #expect(rows.first == .init(side: 2, action: 1, function: 1))
        #expect(rows.filter { $0.side == 1 }.map(\.function) == [0, 6, 5, 8, 0])
    }

    @Test func readsVersionTriples() {
        let versions = Replies.versions(hex("""
            09 31 2c 31 2c 31 31 31 2c 31 2c 32 2c 31 35 35 2c 31 2c 33 2c 31 35 35 2c
            32 2c 31 2c 31 31 31 2c 32 2c 32 2c 31 35 35 2c 32 2c 33 2c 31 35 35 2c
            33 2c 31 2c 31 31 31 2c 33 2c 32 2c 31 30 30 2c 33 2c 33 2c 31 30 30
            """))
        #expect(versions.count == 9)
        #expect(versions.first == [1, 1, 111])
        #expect(versions[7] == [3, 2, 100], "the case reports 100, not 155")
    }

    /// The whole `0112` reply, including the curly apostrophe in the Mac's own name.
    @Test func readsThePairingTable() throws {
        let hosts = Replies.hosts(hex("""
            04 a4 83 e7 2b 19 5f 18 02 01 15 4d 61 63 42 6f 6f 6b 20 41 69 72 20 20 20 20 20 20 20 20 20 00
               3c 52 82 9e 44 b7 0f 02 00 0c 50 69 78 65 6c 20 38 20 20 20 20 00
               f0 2f 74 5a 8e 31 07 00 00 04 70 72 6f 00
               9c 6b 00 12 7d f5 0b 00 00 08 75 62 75 6e 74 75 20 00
            """))
        #expect(hosts.count == 4)
        #expect(hosts.first?.name == "MacBook Air")
        #expect(hosts.first?.mac == "A4:83:E7:2B:19:5F")
        #expect(hosts.first?.thisDevice == true)
        #expect(hosts.map(\.isConnected) == [true, true, false, false])
        #expect(hosts.map(\.name) == ["MacBook Air", "Pixel 8", "thinkpad", "ubuntu"])
    }

    /// A truncated reply must produce fewer records, never a crash or a garbage name.
    @Test func stopsAtATruncatedEntry() {
        let hosts = Replies.hosts(hex("02 a4 83 e7 2b 19 5f 18 02 01 15 4d 61 63 42"))
        #expect(hosts.isEmpty)
    }
}

private func hex(_ text: String) -> [UInt8] {
    let clean = text.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: " ", with: "")
    var out: [UInt8] = []
    var index = clean.startIndex
    while index < clean.endIndex, let next = clean.index(index, offsetBy: 2, limitedBy: clean.endIndex) {
        out.append(UInt8(clean[index..<next], radix: 16) ?? 0)
        index = next
    }
    return out
}
