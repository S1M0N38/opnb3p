import Foundation

/// One function per control the app can change, each with the read that proves it landed.
///
/// The ack is not evidence: presets above 6 and masks like `02` are acked and then ignored.
extension BudsModel {
    // MARK: - writes

    /// The noise mode. No read-back follows: a read answers "off" whenever no bud is in an ear, so
    /// trusting it made the picker flick to Off and back. The push `0204 03` is the device stating the
    /// mode, and a refusal (status `0E`, no bud worn) puts the picker back on what is really applied.
    func applyNoise() async {
        guard isLive else { return }
        isWritingNoise = true
        defer { isWritingNoise = false }
        let requested = noise
        guard let reply = await device.request(Write.noise, [0x01, 0x01, requested.mask]) else {
            linkLog("noise write \(requested) SILENT, reverting to \(effectiveNoise)")
            fill { noise = effectiveNoise }
            return
        }
        linkLog("noise write \(requested) status \(reply.payload.first.map { String(format: "%02x", $0) } ?? "none")")
        guard reply.payload.first == 0x00 else {
            linkLog("noise write refused, reverting to \(effectiveNoise)")
            fill { noise = effectiveNoise }
            return
        }
    }

    func applyFeature(_ feature: Feature, _ on: Bool) async {
        guard isLive else { return }
        _ = await device.request(Write.feature, [feature.rawValue, on ? 0x01 : 0x00])
        try? await Task.sleep(for: .milliseconds(400))
        await readFeatures()
    }

    /// A built-in preset is one byte on `0406`. Above 6 that command is acked and ignored, so a custom
    /// curve is made active by writing the record itself with action `02`.
    func applyEQ() async {
        guard isLive else { return }
        guard eq.isCustom else {
            _ = await device.request(Write.preset, [eq.id])
            try? await Task.sleep(for: .milliseconds(400))
            await readEQ()
            return
        }
        if let record = customRecord {
            _ = await device.request(Write.eqRecord, record.payload(action: 0x02))
        } else {
            await createCustomRecord()
        }
        try? await Task.sleep(for: .milliseconds(400))
        await readEQ()
    }

    /// Editing a gain rewrites the one custom curve. The device holds three slots and the app never takes
    /// a second one: the curve is created on first edit and updated in place from then on.
    func applyGains() async {
        guard isLive, eq.isCustom else { return }
        if var record = customRecord {
            record.gains = gains
            _ = await device.request(Write.eqRecord, record.payload(action: 0x02))
        } else {
            await createCustomRecord()
        }
        try? await Task.sleep(for: .milliseconds(400))
        await readEQ()
    }

    /// Action `01` creates: the device assigns the id and makes the record active. The id byte sent is a
    /// placeholder — this unit answers with the id it chose.
    private func createCustomRecord() async {
        let record = EQRecord(eqId: 0x07, name: String(localized: "Custom"), gains: gains)
        _ = await device.request(Write.eqRecord, record.payload(action: 0x01))
    }

    /// The range travels with the value: the device takes all three and rejects a value outside them.
    func applyBass() async {
        guard isLive else { return }
        let low = UInt8(bitPattern: Int8(clamping: bassRange.lowerBound))
        let high = UInt8(bitPattern: Int8(clamping: bassRange.upperBound))
        let current = UInt8(bitPattern: Int8(clamping: bass))
        _ = await device.request(Write.bass, [low, high, current])
        try? await Task.sleep(for: .milliseconds(300))
        await readBass()
    }

    /// `040B <count>{<mac 6><action>}`: action 0 disconnects the host and keeps its pairing. Action 2
    /// would be "forget" and this firmware does not implement it, so the app does not offer it.
    func disconnect(_ host: BudsSnapshot.Host) async {
        guard isLive, let mac = host.macBytes else { return }
        _ = await device.request(0x040B, [0x01] + mac + [0x00])
        try? await Task.sleep(for: .milliseconds(500))
        await readHosts()
    }

    func applyRing() async {
        guard isLive else { return }
        _ = await device.request(Write.ring, [ringing ? 0x01 : 0x00])
    }

    /// Writes one side's five rows back into the whole ten-row table, because the device takes the table
    /// whole: the other side's rows are read and sent back untouched.
    func applyGestures(side: UInt8) async {
        let id = side == 1 ? leftProfileID : rightProfileID
        guard isLive, let profile = profiles.first(where: { $0.id == id }) else { return }
        guard let reply = await device.request(Read.gestures) else { return }
        let rows = Replies.gestures(Array(reply.payload.dropFirst()))
        guard rows.count == 10 else { return }
        var table: [UInt8] = [UInt8(rows.count)]
        for row in rows {
            var function = row.function
            if row.side == side,
               let gesture = BudsSnapshot.Gesture(code: row.action),
               let action = profile.steps.first(where: { $0.gesture == gesture })?.action {
                function = action.code
            }
            table += [row.side, 0x01, row.action, function]
        }
        _ = await device.request(Write.gestures, table)
        try? await Task.sleep(for: .milliseconds(400))
        await readGestures()
    }
}
