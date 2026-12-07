import Foundation

/// The buds telling the app what changed. Nothing here asks for anything.
extension BudsModel {
    // MARK: - pushes

    /// Pushes: the buds telling us what changed, with no request of ours involved.
    func apply(_ frame: Frame) {
        // A push has no status byte — only replies do. Dropping one here silently misread every push:
        // `0504 05` became empty and a wear push started at the wrong field.
        let payload = frame.payload
        switch frame.cmd {
        case 0x0204:
            guard let event = payload.first else { return }
            let body = Array(payload.dropFirst())
            switch event {
            case 0x01: applyBatteryPush(body)
            case 0x02: applyWearPush(body)
            case 0x03: applyNoisePush(body)
            case 0x05: fill { gameMode = body.first.map { $0 != 0 } ?? gameMode }
            case 0x06: fill { hosts = Replies.hosts(body) }
            default: break
            }
        case 0x0503 where payload.count >= 3:
            applyFeaturePush(id: payload[1], on: payload[2] != 0)
        case 0x0504:
            // The new active id. A custom id needs the record to name it, so this waits for a read.
            if let id = Replies.eqId(payload), let choice = eqChoices.first(where: { $0.id == id }) {
                fill { eq = choice }
                Task { await readEQ() }
            }
        case 0x0508:
            if let value = Replies.bass(payload) { fill { bass = value.value } }
        default:
            break
        }
    }

    private func applyBatteryPush(_ body: [UInt8]) {
        fill {
            for (entity, reading) in Replies.battery(body) {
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
            lastSeen = .now
        }
    }

    private func applyWearPush(_ body: [UInt8]) {
        fill {
            for (entity, mask) in Replies.wear(body) {
                switch entity {
                case 1: snapshot.left.placement = BudsSnapshot.Placement(mask: mask)
                case 2: snapshot.right.placement = BudsSnapshot.Placement(mask: mask)
                case 3: snapshot.caseState.lidOpen = mask & 0x04 != 0
                default: break
                }
            }
        }
    }

    /// `0204 03 <entity> <selector> <mask>`: entity 1 states the mode in force, entity 4 the level Auto
    /// applies, and the selector byte is always `01`.
    ///
    /// Reading the second byte as the mask made every ANC push look like "Off" — `01` is the selector,
    /// not a mode — and the picker flipped to Off after each selection.
    private func applyNoisePush(_ body: [UInt8]) {
        guard body.count >= 3, let mask = BudsSnapshot.Noise(mask: body[2]) else { return }
        linkLog("noise push entity \(body[0]) mask \(body[2])")
        fill {
            if body[0] == 0x04 {
                effectiveNoise = mask
            } else {
                noise = mask
                effectiveNoise = mask
            }
        }
    }

    private func applyFeaturePush(id: UInt8, on: Bool) {
        fill {
            switch Feature(rawValue: id) {
            case .autoPlayPause: autoPlayPause = on
            case .gameMode: gameMode = on
            case .dualConnection: dualConnect = on
            case .bassWave: bassOn = on
            case nil: break
            }
        }
    }
}
