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

    static let service = CBUUID(string: "0000079A-D102-11E1-9B23-00025B00A5A5")
    static let writeUUID = CBUUID(string: "0100079A-D102-11E1-9B23-00025B00A5A5")
    static let notifyUUID = CBUUID(string: "0200079A-D102-11E1-9B23-00025B00A5A5")

    var central: CBCentralManager?
    var peripheral: CBPeripheral?
    var writer: CBCharacteristic?
    /// Exposed so the session can say why a read did nothing.
    var hasWriter: Bool { writer != nil }
    var notifier: CBCharacteristic?
    private var seq: UInt8 = 1
    var waiting: (cmd: UInt16, continuation: CheckedContinuation<Frame?, Never>)?
    /// Identifiers that connected but never answered. These buds rotate their address, and a stale one can
    /// still report "connected" while nothing behind it serves — so a silent link is not trusted twice.
    var silent: Set<UUID> = []
    var restarts = 0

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
    func answerClock(seq: UInt8) {
        guard let peripheral, let writer else { return }
        var seconds = UInt32(Date.now.timeIntervalSince1970).littleEndian
        let clock = withUnsafeBytes(of: &seconds) { Array($0) }
        let frame = Frame(cmd: 0x8500, seq: seq, payload: [0x00] + clock)
        peripheral.writeValue(Data(frame.bytes), for: writer, type: .withoutResponse)
    }

    /// One more scan after a silent link, but not forever: three tries and the app says it cannot find
    /// the buds rather than spinning.
    func restart() {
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

    func set(_ next: BudsModel.Link) {
        guard link != next else { return }
        linkLog("\(link) -> \(next)")
        link = next
        onChange(next)
    }

    func connect(_ peripheral: CBPeripheral) {
        self.peripheral = peripheral
        peripheral.delegate = self
        central?.connect(peripheral)
    }
}
