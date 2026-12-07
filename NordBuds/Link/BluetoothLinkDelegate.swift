import CoreBluetooth
import Foundation

/// The CoreBluetooth half of the link: discovery, the service handshake, and replies arriving as
/// notifications. It is a separate file because it is a separate job — `BluetoothLink` decides what the app
/// is allowed to believe, this translates what the stack reports.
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
