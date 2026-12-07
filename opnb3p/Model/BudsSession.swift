import Foundation

/// What fills the model from the buds and what carries an edit back.
///
/// Every command here is one measured on this unit — `docs/wire.md` is the reference and the wire wins
/// any argument. Reads run one at a time because replies are matched by command, and each write is
/// followed by the one read that answers for it: this firmware acks writes it then ignores.
extension BudsModel {
    /// The commands the app reads.
    enum Read {
        static let battery: UInt16 = 0x0106
        static let wear: UInt16 = 0x0109
        static let versions: UInt16 = 0x0105
        static let noise: UInt16 = 0x010C
        static let preset: UInt16 = 0x010F
        static let eqRecords: UInt16 = 0x0122
        static let bass: UInt16 = 0x0124
        static let features: UInt16 = 0x010D
        static let hosts: UInt16 = 0x0112
        static let gestures: UInt16 = 0x0108
    }

    /// The commands the app writes.
    enum Write {
        static let noise: UInt16 = 0x0404
        static let feature: UInt16 = 0x0403
        static let preset: UInt16 = 0x0406
        static let eqRecord: UInt16 = 0x0418
        static let bass: UInt16 = 0x041B
        static let gestures: UInt16 = 0x0401
        static let ring: UInt16 = 0x0400
        static let window: UInt16 = 0x040B
    }

    /// Feature ids, all verified against the device.
    enum Feature: UInt8 {
        case autoPlayPause = 0x04
        case gameMode = 0x06
        case dualConnection = 0x11
        case bassWave = 0x1D
    }

    func start() {
        device.onChange = { [weak self] next in
            guard let self else { return }
            if link == .ready, next != .ready { lastSeen = .now }
            link = next
            if next == .ready { Task { await refresh() } }
        }
        device.onPush = { [weak self] frame in
            self?.apply(frame)
        }
        device.start()
    }

    func stop() {
        device.stop()
    }

    /// Runs a model update that came from the buds, so the property observers stay quiet and nothing
    /// bounces back as a write. Every read goes through it.
    func fill(_ body: () -> Void) {
        isFilling = true
        body()
        isFilling = false
    }

    /// The buds were asleep or out of range; ask again rather than waiting for a relaunch.
    func retry() {
        device.start()
    }
    // MARK: - reads

    /// Everything the sections display, from the buds rather than from a fixture.
    func refresh() async {
        linkLog("refresh start, writer \(device.hasWriter)")
        await readBattery()
        await readWear()
        await readVersions()
        await readNoise()
        await readEQ()
        await readBass()
        await readFeatures()
        await readHosts()
        await readGestures()
    }
}
