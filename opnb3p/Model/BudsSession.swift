import Foundation

/// What fills the model from the buds: the boot read on connect, and the pushes afterwards.
///
/// Every command and layout here is one measured on this unit — `docs/wire.md` is the reference, and a
/// disagreement means the wire won. Reads are done in sequence because replies are matched per command:
/// one request in flight at a time.
extension BudsModel {
    /// The commands the app reads on connect, in order.
    private enum Read {
        static let battery: UInt16 = 0x0106
        static let wear: UInt16 = 0x0109
        static let versions: UInt16 = 0x0105
        static let noise: UInt16 = 0x010C
        static let preset: UInt16 = 0x010F
        static let bass: UInt16 = 0x0124
        static let features: UInt16 = 0x010D
        static let hosts: UInt16 = 0x0112
        static let gestures: UInt16 = 0x0108
    }

    /// The feature ids the app uses, all verified against the device.
    private enum Feature {
        static let autoPlayPause: UInt8 = 0x04
        static let gameMode: UInt8 = 0x06
        static let dualConnection: UInt8 = 0x11
        static let bassWave: UInt8 = 0x1D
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

    /// The buds are asleep or went out of range; ask again rather than waiting for a relaunch.
    func retry() {
        device.start()
    }

    /// The boot read: everything the sections display, from the buds rather than from a fixture.
    func refresh() async {
        if let reply = await device.request(Read.battery) { applyBattery(Array(reply.payload.dropFirst())) }
        if let reply = await device.request(Read.wear) { applyWear(Array(reply.payload.dropFirst())) }
        if let reply = await device.request(Read.versions) { applyVersions(Array(reply.payload.dropFirst())) }
        if let reply = await device.request(Read.noise, [0x01, 0x01]) {
            if let mask = Replies.noise(Array(reply.payload.dropFirst())) {
                effectiveNoise = mask
                // A read cannot report Auto: it answers with the level Auto chose, so the mode is only
                // overwritten when it is not Auto.
                if noise != .auto { noise = mask }
            }
        }
        if let reply = await device.request(Read.preset), let preset = Replies.eqPreset(Array(reply.payload.dropFirst())) {
            eqPreset = preset
        }
        if let reply = await device.request(Read.bass), let bass = Replies.bass(Array(reply.payload.dropFirst())) {
            self.bass = bass.value
            self.bassRange = bass.range
        }
        if let reply = await device.request(Read.features, [0x04, 0x06, 0x11, 0x1D]) {
            applyFeatures(Replies.features(Array(reply.payload.dropFirst())))
        }
        if let reply = await device.request(Read.hosts) {
            let table = Replies.hosts(Array(reply.payload.dropFirst()))
            hosts = table
            snapshot.hosts = table
        }
        if let reply = await device.request(Read.gestures) {
            applyGestures(Replies.gestures(Array(reply.payload.dropFirst())))
        }
    }

    /// Pushes: the buds telling us what changed, with no request of ours involved.
    func apply(_ frame: Frame) {
        let payload = Array(frame.payload.dropFirst())
        switch frame.cmd {
        case 0x0204:
            guard let event = payload.first else { return }
            let body = Array(payload.dropFirst())
            switch event {
            case 0x01: applyBattery(body)
            case 0x02: applyWear(body)
            case 0x03: applyNoisePush(body)
            case 0x05: if let value = body.first { gameMode = value != 0 }
            case 0x06: hosts = Replies.hosts(body)
            default: break
            }
        case 0x0503:
            // `01 <feature id> <0|1>`
            if payload.count >= 3 {
                applyFeatures([payload[1]: payload[2] != 0])
            }
        case 0x0504:
            if let preset = Replies.eqPreset(payload) { eqPreset = preset }
        case 0x0508:
            if let value = Replies.bass(payload) {
                bass = value.value
                bassRange = value.range
            }
        default:
            break
        }
    }

    private func applyBattery(_ body: [UInt8]) {
        for (entity, reading) in Replies.battery(body) {
            switch entity {
            case 1: (snapshot.left.battery, snapshot.left.charging) = (reading.percent, reading.charging)
            case 2: (snapshot.right.battery, snapshot.right.charging) = (reading.percent, reading.charging)
            case 3: (snapshot.caseState.battery, snapshot.caseState.pluggedIn) = (reading.percent, reading.charging)
            default: break
            }
        }
        lastSeen = .now
    }

    private func applyWear(_ body: [UInt8]) {
        for (entity, mask) in Replies.wear(body) {
            switch entity {
            case 1: snapshot.left.placement = BudsSnapshot.Placement(mask: mask)
            case 2: snapshot.right.placement = BudsSnapshot.Placement(mask: mask)
            case 3: snapshot.caseState.lidOpen = mask & 0x04 != 0
            default: break
            }
        }
    }

    /// `0204 03 <entity> <mask>`: entity 1 is the mode in force, entity 4 the level Auto is applying.
    private func applyNoisePush(_ body: [UInt8]) {
        guard body.count >= 2, let mask = BudsSnapshot.Noise(mask: body[1]) else { return }
        if body[0] == 0x04 {
            effectiveNoise = mask
        } else {
            noise = mask
            effectiveNoise = mask
        }
    }

    private func applyFeatures(_ features: [UInt8: Bool]) {
        if let value = features[Feature.autoPlayPause] { autoPlayPause = value }
        if let value = features[Feature.gameMode] { gameMode = value }
        if let value = features[Feature.dualConnection] { dualConnect = value }
        if let value = features[Feature.bassWave] { bassOn = value }
    }

    /// `device,field,value`: the buds and the case report their own triples.
    private func applyVersions(_ body: [UInt8]) {
        let rows = Replies.versions(body)
        func value(device: Int, field: Int) -> Int? {
            rows.first { $0[0] == device && $0[1] == field }?.last
        }
        guard
            let major = value(device: 1, field: 2),
            let minor = value(device: 1, field: 3),
            let caseMajor = value(device: 3, field: 2)
        else { return }
        snapshot.firmware = "\(major).\(minor).\(caseMajor)"
    }

    /// Rows are per side; the library holds one profile per side as the buds arrive with it.
    private func applyGestures(_ rows: [Replies.Row]) {
        for (side, name) in [(UInt8(1), "Left"), (UInt8(2), "Right")] {
            let actions = rows.filter { $0.side == side }.compactMap { BudsSnapshot.Action(code: $0.function) }
            guard actions.count == BudsSnapshot.Gesture.allCases.count else { continue }
            guard let index = profiles.firstIndex(where: { $0.name == name }) else {
                profiles.append(GestureProfile(name: String(localized: "\(name)"), actions: actions))
                continue
            }
            profiles[index] = GestureProfile(id: profiles[index].id, name: profiles[index].name, actions: actions)
        }
    }
}
