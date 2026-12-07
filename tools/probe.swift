import CoreBluetooth
import Foundation

// NordBuds probe — the wire, without a UI in the way. Not the app and not shipped: the app will
// talk through DeviceLink, and this is how a protocol question gets answered in seconds while
// that seam is being built. Everything it prints is raw.
//
//   probe scan [sec]              what is advertising, and whether it advertises the vendor service
//   probe connect [sec]           connect, list the characteristics, subscribe, report the write budget
//   probe send <cmd> [payload]    one request (hex, e.g. `010c 0101`); prints the reply
//   probe read                    the boot sequence: 0100 0103 0105 0106 0109 010c 010f 0112
//   probe watch [sec]             print every inbound frame; press a stem to see a push
//
// The peripheral identifier is remembered in .build/probe.peripheral so later runs skip scanning.

let service = CBUUID(string: "0000079A-D102-11E1-9B23-00025B00A5A5")
let writeChar = CBUUID(string: "0100079A-D102-11E1-9B23-00025B00A5A5")
let notifyChar = CBUUID(string: "0200079A-D102-11E1-9B23-00025B00A5A5")
let remembered = URL(fileURLWithPath: ".build/probe.peripheral")

/// Unbuffered: a watcher runs in the background and its log must be readable while it is still alive.
func say(_ text: String = "") {
    let stamp = Date.now.formatted(.dateTime.hour().minute().second().secondFraction(.fractional(3)))
    print("\(stamp) \(text)")
    fflush(stdout)
}

func hex(_ bytes: [UInt8]) -> String {
    bytes.isEmpty ? "(empty)" : bytes.map { String(format: "%02x", $0) }.joined(separator: " ")
}

func parseHex(_ text: String) -> [UInt8]? {
    let clean = text.replacingOccurrences(of: "0x", with: "").replacingOccurrences(of: " ", with: "")
    guard !clean.isEmpty, clean.count % 2 == 0 else { return nil }
    var out: [UInt8] = []
    var index = clean.startIndex
    while index < clean.endIndex {
        let next = clean.index(index, offsetBy: 2)
        guard let byte = UInt8(clean[index..<next], radix: 16) else { return nil }
        out.append(byte)
        index = next
    }
    return out
}

// MARK: - frame

/// `AA <LEN:LEB128> <SLICE> 00 [FSN] <CMD LE16> <SEQ> <PAYLEN LE16> <PAYLOAD>`.
/// SLICE comes before the reserved zero; whole messages are `00 00` either way.
struct Frame {
    var slice: UInt8 = 0
    var fsn: UInt8 = 0
    var cmd: UInt16
    var seq: UInt8
    var payload: [UInt8]

    var bytes: [UInt8] {
        var body: [UInt8] = [slice, 0]
        if slice != 0 { body.append(fsn) }
        body += [UInt8(cmd & 0xFF), UInt8(cmd >> 8), seq, UInt8(payload.count & 0xFF), UInt8(payload.count >> 8)]
        return [0xAA] + leb(body.count + payload.count) + body + payload
    }

    static func decode(_ bytes: [UInt8]) -> Frame? {
        // The smallest legal frame is AA + LEN + a 7-byte body: a decoder that wants 10 drops every ack.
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
        guard body.count >= 7, body[1] == 0 else { return nil }
        var cursor = 2, fsn: UInt8 = 0
        if body[0] != 0 {
            guard body.count >= 8 else { return nil }
            fsn = body[cursor]
            cursor += 1
        }
        guard body.count >= cursor + 5 else { return nil }
        let cmd = UInt16(body[cursor]) | UInt16(body[cursor + 1]) << 8
        let seq = body[cursor + 2]
        let claimed = Int(body[cursor + 3]) | Int(body[cursor + 4]) << 8
        cursor += 5
        // LEN is the boundary, not PAYLEN: this firmware writes PAYLEN a byte short on some replies.
        guard body.count >= cursor + claimed else { return nil }
        return Frame(slice: body[0], fsn: fsn, cmd: cmd, seq: seq, payload: Array(body[cursor...]))
    }
}

func leb(_ value: Int) -> [UInt8] {
    var value = value, out: [UInt8] = []
    repeat {
        var byte = UInt8(value & 0x7F)
        value >>= 7
        if value != 0 { byte |= 0x80 }
        out.append(byte)
    } while value != 0
    return out
}

// MARK: - link

/// Blocking: every call waits on a semaphore while CoreBluetooth runs on its own queue.
final class Probe: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate, @unchecked Sendable {
    private let queue = DispatchQueue(label: "NordBuds.probe")
    private let lock = NSLock()
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writer: CBCharacteristic?
    private var notifier: CBCharacteristic?
    private var found: [UUID: (CBPeripheral, String, Int, [String: Any])] = [:]
    private var seq: UInt8 = 1
    private final class Box { var frame: Frame? }
    private var pending: [(cmd: UInt16, seq: UInt8, sem: DispatchSemaphore, box: Box)] = []
    private var sliceHead: Frame?
    private let ready = DispatchSemaphore(value: 0)
    private let powered = DispatchSemaphore(value: 0)

    override init() {
        super.init()
        queue.sync { central = CBCentralManager(delegate: self, queue: queue) }
        guard powered.wait(timeout: .now() + 10) == .success else {
            exit(1)
        }
        guard central.state == .poweredOn else {
            say("bluetooth: \(name(central.state)) — turn it on, or this process has no permission")
            exit(1)
        }
    }

    func name(_ state: CBManagerState) -> String {
        switch state {
        case .poweredOn: "on"
        case .poweredOff: "off"
        case .unauthorized: "unauthorized"
        case .unsupported: "unsupported"
        case .resetting: "resetting"
        case .unknown: "unknown"
        @unknown default: "?"
        }
    }

    func scan(_ seconds: Double) -> [(CBPeripheral, String, Int, [String: Any])] {
        queue.sync { found.removeAll() }
        queue.sync { central.scanForPeripherals(withServices: nil, options: nil) }
        Thread.sleep(forTimeInterval: seconds)
        queue.sync { central.stopScan() }
        return queue.sync { found.values.map { ($0.0, $0.1, $0.2, $0.3) } }
            .sorted { $0.2 > $1.2 }
    }

    func connect(_ id: UUID) -> Bool {
        let known: CBPeripheral? = queue.sync {
            found[id]?.0 ?? central.retrievePeripherals(withIdentifiers: [id]).first
        }
        guard let known else { return false }
        queue.sync {
            known.delegate = self
            peripheral = known
            central.connect(known, options: nil)
        }
        return ready.wait(timeout: .now() + 20) == .success
    }

    var budget: Int { queue.sync { peripheral?.maximumWriteValueLength(for: .withoutResponse) ?? 0 } }

    /// Write a frame with a sequence chosen by the caller: a reply to a request the *buds* made echoes
    /// its seq, so it cannot go through `send`.
    func write(cmd: UInt16, seq: UInt8, payload: [UInt8] = []) {
        guard let peripheral, let writer else { return }
        let frame = Frame(cmd: cmd, seq: seq, payload: payload)
        say("-> \(String(format: "%04x", cmd)) seq \(String(format: "%02x", seq)) \(hex(payload))")
        peripheral.writeValue(Data(frame.bytes), for: writer, type: .withoutResponse)
    }

    /// One request, one reply. `nil` on silence — which is normal: an unimplemented command never answers.
    func send(_ cmd: UInt16, _ payload: [UInt8] = [], timeout: Double = 3) -> Frame? {
        let box = Box()
        let semaphore = DispatchSemaphore(value: 0)
        let mySeq = lock.withLock { () -> UInt8 in
            defer { seq = seq &+ 1 == 0xFF ? 1 : seq &+ 1 }
            return seq
        }
        lock.withLock { pending.append((cmd, mySeq, semaphore, box)) }
        defer { lock.withLock { pending.removeAll { $0.seq == mySeq } } }

        guard let peripheral, let writer else { return nil }
        var frames: [Frame] = []
        let room = max(budget - 9, 20)
        if payload.count + 9 <= budget {
            frames = [Frame(cmd: cmd, seq: mySeq, payload: payload)]
        } else {
            var rest = payload[...], fsn: UInt8 = 0
            while !rest.isEmpty {
                let piece = Array(rest.prefix(room))
                rest = rest.dropFirst(piece.count)
                frames.append(Frame(slice: rest.isEmpty ? 3 : (fsn == 0 ? 1 : 2), fsn: fsn, cmd: cmd, seq: mySeq, payload: piece))
                fsn &+= 1
            }
        }
        for frame in frames {
            peripheral.writeValue(Data(frame.bytes), for: writer, type: .withoutResponse)
        }
        guard semaphore.wait(timeout: .now() + timeout) == .success else { return nil }
        return box.frame
    }

    // MARK: delegate

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        powered.signal()
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? "?"
        lock.withLock { found[peripheral.identifier] = (peripheral, name, RSSI.intValue, advertisementData) }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([service])
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        say("connect failed: \(error?.localizedDescription ?? "?")")
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        say("disconnected: \(error?.localizedDescription ?? "by the buds or by us")")
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else {
            say("no service \(service.uuidString): the buds answered without it")
            return
        }
        for service in services {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        say("service \(service.uuid.uuidString)")
        for characteristic in service.characteristics ?? [] {
            say("  char \(characteristic.uuid.uuidString)  \(properties(characteristic.properties))")
            if characteristic.uuid == writeChar { writer = characteristic }
            if characteristic.uuid == notifyChar {
                notifier = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
        ready.signal()
    }

    func properties(_ properties: CBCharacteristicProperties) -> String {
        var names: [String] = []
        if properties.contains(.read) { names.append("read") }
        if properties.contains(.write) { names.append("write") }
        if properties.contains(.writeWithoutResponse) { names.append("writeWithoutResponse") }
        if properties.contains(.notify) { names.append("notify") }
        if properties.contains(.indicate) { names.append("indicate") }
        return names.isEmpty ? "none" : names.joined(separator: "+")
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard let data = characteristic.value, let frame = Frame.decode([UInt8](data)) else {
            say("<- undecodable: \(hex([UInt8](characteristic.value ?? Data())))")
            return
        }
        deliver(frame)
    }

    private func deliver(_ frame: Frame) {
        var frame = frame
        if frame.slice != 0 {
            guard var head = sliceHead else {
                guard frame.slice == 1 else { return }
                sliceHead = frame
                return
            }
            head.payload += frame.payload
            if frame.slice == 3 {
                sliceHead = nil
                frame = Frame(cmd: head.cmd, seq: head.seq, payload: head.payload)
            } else {
                sliceHead = head
                return
            }
        }
        var matched = false
        lock.withLock {
            if let index = pending.firstIndex(where: { $0.cmd | 0x8000 == frame.cmd && $0.seq == frame.seq }) {
                pending[index].box.frame = frame
                pending[index].sem.signal()
                matched = true
            }
        }
        if !matched, frame.cmd == 0x0500 {
            // The buds ask the host to sync its clock; ignoring it is documented to reset the link.
            var seconds = UInt32(Date().timeIntervalSince1970).littleEndian
            let clock = withUnsafeBytes(of: &seconds) { Array($0) }
            write(cmd: 0x8500, seq: frame.seq, payload: [0x00] + clock)
        }
        guard !matched else { return }
        say("<- push cmd \(String(format: "%04x", frame.cmd)) seq \(String(format: "%02x", frame.seq)) \(hex(frame.payload))")
    }
}

func describe(_ value: Any) -> String {
    switch value {
    case let list as [CBUUID]: list.map(\.uuidString).joined(separator: ", ")
    case let data as Data: hex([UInt8](data))
    case let number as NSNumber: "\(number)"
    default: "\(value)"
    }
}

/// `send`, `read` and `watch` all need the link; `scan` and `connect` build it.
func connected(_ probe: Probe, seconds: Double) -> Bool {
    if let stored = try? String(contentsOf: remembered, encoding: .utf8),
       let id = UUID(uuidString: stored.trimmingCharacters(in: .whitespacesAndNewlines)),
       probe.connect(id) {
        return true
    }
    let peers = probe.scan(seconds).filter { $0.1.localizedCaseInsensitiveContains("buds") }
    guard let peer = peers.first else {
        say("no buds in \(seconds)s — lid open and buds in range?")
        return false
    }
    say("connecting to \(peer.1) \(peer.0.identifier)")
    guard probe.connect(peer.0.identifier) else {
        say("did not connect")
        return false
    }
    try? peer.0.identifier.uuidString.write(to: remembered, atomically: true, encoding: .utf8)
    return true
}

// MARK: - commands

let arguments = CommandLine.arguments.dropFirst()
let command = arguments.first ?? "help"
let probe = Probe()

switch command {
case "scan":
    let seconds = Double(arguments.dropFirst().first ?? "") ?? 4
    let peers = probe.scan(seconds)
    say("\(peers.count) peripherals in \(seconds)s")
    for (peripheral, name, rssi, advertisement) in peers {
        say("  \(rssi.formatted(.number.sign(strategy: .always())))\tdBm  \(name)\t\(peripheral.identifier)")
        let interesting = name.localizedCaseInsensitiveContains("buds") || name.contains("OnePlus")
        guard interesting else { continue }
        for (key, value) in advertisement.sorted(by: { $0.key < $1.key }) {
            say("      \(key) = \(describe(value))")
        }
    }

case "connect":
    let seconds = Double(arguments.dropFirst().first ?? "") ?? 4
    if let stored = try? String(contentsOf: remembered, encoding: .utf8), let id = UUID(uuidString: stored.trimmingCharacters(in: .whitespacesAndNewlines)) {
        say("connecting to remembered \(id)")
        if probe.connect(id) {
            say("connected, write budget \(probe.budget) B")
            exit(0)
        }
        say("remembered peripheral did not answer; scanning")
    }
    let peers = probe.scan(seconds).filter { $0.1.localizedCaseInsensitiveContains("buds") }
    guard let peer = peers.first else {
        say("no buds in \(seconds)s — case lid open, buds out of the case or docked")
        exit(1)
    }
    say("connecting to \(peer.1) \(peer.0.identifier)")
    guard probe.connect(peer.0.identifier) else {
        say("did not connect")
        exit(1)
    }
    try? peer.0.identifier.uuidString.write(to: remembered, atomically: true, encoding: .utf8)
    say("connected, write budget \(probe.budget) B")

case "send":
    guard connected(probe, seconds: 6) else { exit(1) }
    let rest = Array(arguments.dropFirst())
    guard let cmdBytes = parseHex(rest.first ?? ""), cmdBytes.count == 2 else {
        say("usage: probe send <cmd-hex> [payload-hex]")
        exit(2)
    }
    let cmd = UInt16(cmdBytes[0]) << 8 | UInt16(cmdBytes[1])
    let payload = parseHex(rest.dropFirst().first ?? "") ?? []
    say("-> \(String(format: "%04x", cmd)) \(hex(payload))")
    if let reply = probe.send(cmd, payload) {
        say("<- \(String(format: "%04x", reply.cmd)) seq \(String(format: "%02x", reply.seq)) status \(hex([reply.payload.first ?? 0xFF]))")
        say("   payload \(hex(Array(reply.payload.dropFirst())))")
    } else {
        say("<- silence (unsupported command, or no bud in an ear)")
    }

case "seq":
    // One connection, many commands: `probe seq 0406:03 010f`. Writes are only proven by the read back.
    guard connected(probe, seconds: 6) else { exit(1) }
    for step in arguments.dropFirst() {
        let parts = step.split(separator: ":", maxSplits: 1).map(String.init)
        guard let cmdBytes = parseHex(parts[0]), cmdBytes.count == 2 else {
            say("bad step \(step)")
            continue
        }
        let cmd = UInt16(cmdBytes[0]) << 8 | UInt16(cmdBytes[1])
        let payload = parts.count > 1 ? (parseHex(parts[1]) ?? []) : []
        if let reply = probe.send(cmd, payload) {
            let status = reply.payload.first ?? 0xFF
            say("\(String(format: "%04x", cmd)) \(hex(payload))  ->  status \(String(format: "%02x", status))  \(hex(Array(reply.payload.dropFirst())))")
        } else {
            say("\(String(format: "%04x", cmd)) \(hex(payload))  ->  silence")
        }
        Thread.sleep(forTimeInterval: 0.25)
    }

case "read":
    guard connected(probe, seconds: 6) else { exit(1) }
    say("write budget \(probe.budget) B")
    let reads: [(UInt16, [UInt8])] = [
        (0x0100, []), (0x0103, []), (0x0105, []), (0x0106, []), (0x0109, []),
        (0x010C, [0x01, 0x01]), (0x010F, []), (0x0112, [])
    ]
    for (cmd, payload) in reads {
        if let reply = probe.send(cmd, payload) {
            let status = reply.payload.first ?? 0xFF
            say("\(String(format: "%04x", cmd))  status \(String(format: "%02x", status))  \(hex(Array(reply.payload.dropFirst())))")
        } else {
            say("\(String(format: "%04x", cmd))  silence")
        }
        Thread.sleep(forTimeInterval: 0.25)
    }

case "watch":
    guard connected(probe, seconds: 6) else { exit(1) }
    let seconds = Double(arguments.dropFirst().first ?? "") ?? 10
    say("watching \(seconds)s — press a stem, wear a bud, change ANC")
    Thread.sleep(forTimeInterval: seconds)

default:
    say("""
    NordBuds probe — the wire, without a UI in the way

      probe scan [sec]              what is advertising, and whether it advertises 079A
      probe connect [sec]           connect, list the characteristics, subscribe
      probe send <cmd> [payload]    one request, hex: probe send 010c 0101
      probe read                    the boot sequence: 0100 0103 0105 0106 0109 010c 010f 0112
      probe watch [sec]             print every inbound frame
    """)
}
