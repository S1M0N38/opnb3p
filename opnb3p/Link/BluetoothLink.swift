import CoreBluetooth
import Foundation

/// The vendor link to one pair of buds, shaped by what this unit actually does.
///
/// Two measured facts decide the design (see `docs/wire.md`): the advertisement carries **no service
/// UUID**, so discovery scans wide and matches the name; and pushes arrive on subscribe alone, so there
/// is no registration command to send. Nothing here slices frames — the largest command is a 41-byte
/// gesture table against a 512-byte budget.
///
/// `make logs` shows these while the link is being brought up on real hardware.
func linkLog(_ message: String) {
    #if DEBUG
    print("[link] \(message)")
    #endif
}

/// CoreBluetooth is given the main queue, so its callbacks land on the same actor as the model. The
/// traffic is a few dozen bytes at a time; keeping one actor is worth more than moving it off-main.
@MainActor
final class BluetoothLink: NSObject {
    /// The advertised name of the one product this app talks to.
    static let advertisedName = "Nord Buds"

    private(set) var link: BudsModel.Link = .idle

    /// Called when the link changes state, on the main actor.
    var onChange: (BudsModel.Link) -> Void = { _ in }
    /// Called for anything the buds send that no request is waiting for: pushes.
    var onPush: (Frame) -> Void = { _ in }

    private static let service = CBUUID(string: "0000079A-D102-11E1-9B23-00025B00A5A5")
    private static let writeUUID = CBUUID(string: "0100079A-D102-11E1-9B23-00025B00A5A5")
    private static let notifyUUID = CBUUID(string: "0200079A-D102-11E1-9B23-00025B00A5A5")

    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var writer: CBCharacteristic?
    /// Exposed so the session can say why a read did nothing.
    var hasWriter: Bool { writer != nil }
    private var notifier: CBCharacteristic?
    private var seq: UInt8 = 1
    private var waiting: (cmd: UInt16, continuation: CheckedContinuation<Frame?, Never>)?
    /// Identifiers that connected but never answered. These buds rotate their address, and a stale one can
    /// still report "connected" while nothing behind it serves — so a silent link is not trusted twice.
    private var silent: Set<UUID> = []
    private var restarts = 0

    /// Starts discovery, or restarts it after the buds went away. Every outcome, including "not
    /// found", arrives through `onChange`.
    ///
    /// Discovery always scans: the identifier CoreBluetooth hands out for these buds **rotates** —
    /// `DC537E59…` in one session, `ED65BE62…` in the next — so remembering it and connecting to it
    /// hangs on a stale handle while the buds advertise in plain sight.
    func start() {
        if let peripheral, peripheral.state != .disconnected {
            central?.cancelPeripheralConnection(peripheral)
        }
        self.peripheral = nil
        writer = nil
        restarts = 0
        set(.connecting)
        if let central {
            central.scanForPeripherals(withServices: nil, options: nil)
        } else {
            central = CBCentralManager(delegate: self, queue: .main)
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard let self, link == .connecting else { return }
            self.central?.stopScan()
            set(.notFound)
        }
    }

    func stop() {
        if let peripheral, peripheral.state != .disconnected {
            central?.cancelPeripheralConnection(peripheral)
        }
        central = nil
        peripheral = nil
        writer = nil
        set(.idle)
    }

    /// One request, one reply: the whole frame, status byte included. `nil` means silence, which on
    /// this firmware is the normal answer to a command it does not implement.
    func request(_ cmd: UInt16, _ payload: [UInt8] = [], timeout: Duration = .seconds(4)) async -> Frame? {
        guard let peripheral, let writer else {
            linkLog("request \(String(format: "%04x", cmd)) with no link")
            return nil
        }
        let frame = Frame(cmd: cmd, seq: nextSeq(), payload: payload)
        let pending = await withCheckedContinuation { continuation in
            waiting = (frame.cmd, continuation)
            linkLog("out \(frame.bytes.map { String(format: "%02x", $0) }.joined(separator: " ")) budget \(peripheral.maximumWriteValueLength(for: .withoutResponse)) state \(peripheral.state.rawValue)")
            peripheral.writeValue(Data(frame.bytes), for: writer, type: .withoutResponse)
            Task { [weak self] in
                try? await Task.sleep(for: timeout)
                self?.expire(frame.cmd)
            }
        }
        return pending
    }

    /// Answers the buds' clock request. Ignoring it is documented to reset the link, and it costs
    /// one frame to answer.
    private func answerClock(seq: UInt8) {
        guard let peripheral, let writer else { return }
        var seconds = UInt32(Date.now.timeIntervalSince1970).littleEndian
        let clock = withUnsafeBytes(of: &seconds) { Array($0) }
        let frame = Frame(cmd: 0x8500, seq: seq, payload: [0x00] + clock)
        peripheral.writeValue(Data(frame.bytes), for: writer, type: .withoutResponse)
    }

    /// One more scan after a silent link, but not forever: three tries and the app says it cannot find
    /// the buds rather than spinning.
    private func restart() {
        restarts += 1
        guard restarts <= 3 else {
            set(.notFound)
            return
        }
        set(.connecting)
        if central == nil {
            // A fresh manager per attempt: the probe proves that a new process talks to these buds while
            // a reused central can hold a half-open link it reports as connected.
            central = CBCentralManager(delegate: self, queue: .main)
        } else {
            central?.scanForPeripherals(withServices: nil, options: nil)
        }
    }

    private func nextSeq() -> UInt8 {
        defer { seq = seq &+ 1 == 0xFF ? 1 : seq &+ 1 }
        return seq
    }

    private func expire(_ cmd: UInt16) {
        guard let waiting, waiting.cmd == cmd else { return }
        self.waiting = nil
        waiting.continuation.resume(returning: nil)
    }

    private func set(_ next: BudsModel.Link) {
        guard link != next else { return }
        linkLog("\(link) -> \(next)")
        link = next
        onChange(next)
    }

    private func connect(_ peripheral: CBPeripheral) {
        self.peripheral = peripheral
        peripheral.delegate = self
        central?.connect(peripheral)
    }
}

// MARK: - CoreBluetooth

extension BluetoothLink: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        linkLog("central \(central.state.rawValue) authorization \(CBCentralManager.authorization.rawValue)")
        switch central.state {
        case .poweredOn:
            // No service UUID in the advertisement: scan wide and match the name.
            central.scanForPeripherals(withServices: nil, options: nil)
        case .poweredOff:
            set(.bluetoothOff)
        case .unauthorized:
            set(.permissionDenied)
        case .unsupported:
            set(.notFound)
        default:
            set(.connecting)
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? ""
        linkLog("candidate \(peripheral.identifier) rssi \(RSSI) name \(name)")
        guard name.contains(Self.advertisedName), !silent.contains(peripheral.identifier) else { return }
        central.stopScan()
        connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([Self.service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        set(.notFound)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        writer = nil
        self.peripheral = nil
        // A clean drop is the buds shutting their radio (lid shut, or they went to sleep) — a state to
        // show, not an error to retry. An error means the link broke underneath us.
        set(error == nil ? .notFound : .linkLost)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        let wanted = peripheral.services?.first { $0.uuid == Self.service }
        guard let wanted else {
            set(.notFound)
            return
        }
        peripheral.discoverCharacteristics(nil, for: wanted)
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        linkLog("service \(service.uuid.uuidString) chars \((service.characteristics ?? []).map { $0.uuid.uuidString.prefix(4) + ":" + String($0.properties.rawValue) })")
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == Self.writeUUID { writer = characteristic }
            if characteristic.uuid == Self.notifyUUID {
                notifier = characteristic
                peripheral.setNotifyValue(true, for: characteristic)
            }
        }
        guard writer != nil else {
            set(.notFound)
            return
        }
        // Nothing is written here: every reply arrives as a notification, so the handshake waits for
        // `didUpdateNotificationStateFor`. Writing before the subscription is live loses the answer.`
    }

    /// The subscription is the moment the channel becomes usable. Connected and subscribed is still not
    /// the same as talking — a link can be reported connected with nothing behind it — so one capability
    /// read decides, and a silent link is dropped instead of being shown as ready.
    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.isNotifying else { return }
        let identifier = peripheral.identifier
        Task { [weak self] in
            guard let self else { return }
            if await request(0x0100, timeout: .seconds(3)) != nil {
                linkLog("handshake answered")
                restarts = 0
                set(.ready)
            } else {
                linkLog("connected but silent \(identifier)")
                silent.insert(identifier)
                self.peripheral = nil
                writer = nil
                central?.cancelPeripheralConnection(peripheral)
                set(.linkLost)
            }
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard let data = characteristic.value else { return }
        linkLog("in \(data.count)B \([UInt8](data).prefix(8).map { String(format: "%02x", $0) }.joined(separator: " "))")
        guard let frame = Frame.decode([UInt8](data)) else {
            linkLog("undecodable")
            return
        }

        if frame.cmd == 0x0500 {
            answerClock(seq: frame.seq)
            return
        }
        // Match on the command, not the sequence: this firmware sometimes re-stamps a reply with its
        // own sequence number. Requests are serialised, so only one command can be in flight.
        if frame.isReply, let waiting, waiting.cmd == frame.request {
            self.waiting = nil
            waiting.continuation.resume(returning: frame)
            return
        }
        onPush(frame)
    }
}
