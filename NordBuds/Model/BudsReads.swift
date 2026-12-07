import Foundation

/// The boot read, one command at a time. Each one is also the confirmation a write reads back, which is
/// why they are separate functions rather than one `refresh` body.
extension BudsModel {
    func readBattery() async {
        guard let reply = await device.request(Read.battery) else { return }
        fill {
            for (entity, reading) in Replies.battery(Array(reply.payload.dropFirst())) {
                switch entity {
                case 1: (snapshot.left.battery, snapshot.left.charging) = (reading.percent, reading.charging)
                case 2: (snapshot.right.battery, snapshot.right.charging) = (reading.percent, reading.charging)
                case 3: snapshot.caseState = .init(
                    battery: reading.percent == 0 ? nil : reading.percent,
                    lidOpen: snapshot.caseState.lidOpen,
                    pluggedIn: reading.charging
                )
                default: break
                }
            }
        }
    }

    func readWear() async {
        guard let reply = await device.request(Read.wear) else { return }
        fill {
            for (entity, mask) in Replies.wear(Array(reply.payload.dropFirst())) {
                switch entity {
                case 1: snapshot.left.placement = BudsSnapshot.Placement(mask: mask)
                case 2: snapshot.right.placement = BudsSnapshot.Placement(mask: mask)
                case 3: snapshot.caseState.lidOpen = mask & 0x04 != 0
                default: break
                }
            }
        }
    }

    func readVersions() async {
        guard let reply = await device.request(Read.versions) else { return }
        let rows = Replies.versions(Array(reply.payload.dropFirst()))
        func value(device: Int, field: Int) -> Int? {
            rows.first { $0[0] == device && $0[1] == field }?.last
        }
        guard
            let major = value(device: 1, field: 2),
            let minor = value(device: 1, field: 3),
            let caseMajor = value(device: 3, field: 2)
        else { return }
        fill { snapshot.firmware = "\(major).\(minor).\(caseMajor)" }
    }

    /// A read cannot report Auto: it answers with the level Auto chose, so the mode is only overwritten
    /// when it is not Auto.
    func readNoise() async {
        guard let reply = await device.request(Read.noise, [0x01, 0x01]) else { return }
        guard let mask = Replies.noise(Array(reply.payload.dropFirst())) else { return }
        linkLog("noise read \(mask.rawValue) (mode was \(noise.rawValue))")
        fill {
            effectiveNoise = mask
            if noise != .auto { noise = mask }
        }
    }

    /// The stored custom curves and which one is active. Ids and names both come from the device: the
    /// records are the user's own ("desk", "Custom1"), so the app never invents a name for them.
    /// The stored custom curve and which entry is active. The app offers one custom slot, so the first
    /// record the device reports is that slot; anything else it holds is left alone and not shown.
    func readEQ() async {
        var records: [EQRecord] = []
        if let reply = await device.request(Read.eqRecords) {
            records = Replies.eqRecords(Array(reply.payload.dropFirst()))
        }
        let active = await device.request(Read.preset).flatMap { Replies.eqId(Array($0.payload.dropFirst())) }
        let record = records.first
        linkLog("eq records \(records.count) active \(active.map(String.init) ?? "none")")
        fill {
            customRecord = record
            eqChoices = EQChoice.builtin + [EQChoice.custom(record)]
            gains = record?.gains ?? Array(repeating: 0, count: EQRecord.frequencies.count)
            guard let active else { return }
            if let record, record.eqId == active {
                eq = EQChoice.custom(record)
            } else if let preset = EQChoice.builtin.first(where: { $0.id == active }) {
                eq = preset
            }
        }
    }

    func readBass() async {
        guard let reply = await device.request(Read.bass) else { return }
        guard let bass = Replies.bass(Array(reply.payload.dropFirst())) else { return }
        fill {
            self.bass = bass.value
            self.bassRange = bass.range
        }
    }

    func readFeatures() async {
        let ids: [UInt8] = [
            Feature.autoPlayPause.rawValue,
            Feature.gameMode.rawValue,
            Feature.dualConnection.rawValue,
            Feature.bassWave.rawValue,
        ]
        // The payload is `<count> <ids…>`: without the count the device answers one id short and pads a
        // zero, which reads as a feature that is off rather than one that was never asked.
        guard let reply = await device.request(Read.features, [UInt8(ids.count)] + ids) else { return }
        guard Replies.features(Array(reply.payload.dropFirst())).count == ids.count else { return }
        let features = Replies.features(Array(reply.payload.dropFirst()))
        fill {
            if let value = features[Feature.autoPlayPause.rawValue] { autoPlayPause = value }
            if let value = features[Feature.gameMode.rawValue] { gameMode = value }
            if let value = features[Feature.dualConnection.rawValue] { dualConnect = value }
            if let value = features[Feature.bassWave.rawValue] { bassOn = value }
        }
    }

    func readHosts() async {
        guard let reply = await device.request(Read.hosts) else { return }
        let table = Replies.hosts(Array(reply.payload.dropFirst()))
        fill {
            hosts = table
            snapshot.hosts = table
        }
    }

    func readGestures() async {
        guard let reply = await device.request(Read.gestures) else { return }
        let rows = Replies.gestures(Array(reply.payload.dropFirst()))
        // The device's rows are the truth about the bud; the library is where a name for them lives. The
        // first read replaces the stand-in library wholesale, so nothing shows actions the buds lack; after
        // that each side is pointed at the profile that matches it, and rows that match nothing are added —
        // a bud running something the library forgot keeps its settings instead of being silently renamed.
        fill {
            for (side, name) in [(UInt8(1), "Left"), (UInt8(2), "Right")] {
                let actions = rows.filter { $0.side == side }.compactMap { BudsSnapshot.Action(code: $0.function) }
                guard actions.count == BudsSnapshot.Gesture.allCases.count else { continue }
                if libraryIsStandIn {
                    libraryIsStandIn = false
                    profiles.removeAll()
                }
                let id = profiles.first { $0.steps.map(\.action) == actions }?.id
                    ?? addProfile(named: String(localized: "\(name)"), actions: actions).id
                if side == 1 { leftProfileID = id } else { rightProfileID = id }
            }
        }
    }
}
