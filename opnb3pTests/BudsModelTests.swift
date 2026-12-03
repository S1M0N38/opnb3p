import Foundation
import Testing
@testable import opnb3p

/// The model's rules with no pixels involved: what the UI is allowed to assume.
///
/// These are the invariants the sections lean on — a host that can be freed
/// without being forgotten, a profile library that always has a selectable
/// profile, and a noise setting that keeps the shape the firmware uses.
@MainActor
struct BudsModelTests {
    private func connected() -> BudsModel { BudsModel(snapshot: .connected) }

    @Test func disconnectFreesTheLinkAndKeepsThePairing() throws {
        let model = connected()
        let host = try #require(model.hosts.first)
        model.disconnect(host)
        let after = try #require(model.hosts.first { $0.id == host.id })
        #expect(after.isConnected == false)
        #expect(after.playing == false)
    }

    @Test func forgetDeletesThePairing() throws {
        let model = connected()
        let host = try #require(model.hosts.first)
        let before = model.hosts.count
        model.forget(host)
        #expect(model.hosts.count == before - 1)
        #expect(model.hosts.contains { $0.id == host.id } == false)
    }

    @Test func everyNoiseMaskIsDistinctAndDetectable() {
        let masks = BudsSnapshot.Noise.allCases.map(\.mask)
        #expect(Set(masks).count == masks.count)
        for noise in BudsSnapshot.Noise.allCases {
            #expect(BudsSnapshot.Noise(mask: noise.mask) == noise)
        }
        #expect(BudsSnapshot.Noise(mask: 0x02) == nil, "02 is acked and ignored by the firmware")
    }

    /// Auto is announced in a push and reported as the level it chose, so both must be kept.
    @Test func autoKeepsItsOwnModeApartFromTheEffectiveLevel() {
        let model = connected()
        model.noise = .auto
        model.effectiveNoise = .low
        #expect(model.noise == .auto)
        #expect(model.effectiveNoise == .low)
    }

    @Test(arguments: BudsSnapshot.Noise.allCases)
    func everyNoiseStateRoundTrips(_ noise: BudsSnapshot.Noise) {
        let model = connected()
        model.noise = noise
        #expect(model.noise == noise)
    }

    @Test func theSnapshotSeedsTheNoiseItMeasured() {
        #expect(connected().noise == .high)
    }

    // MARK: Link and notice

    @Test func aLiveLinkSaysNothing() {
        #expect(connected().notice == nil)
        #expect(connected().isLive)
    }

    @Test func asleepInCaseIsNotFoundPlusADockedReading() {
        let asleep = BudsModel(
            snapshot: .asleepInCase,
            link: .notFound,
            lastSeen: Date(timeIntervalSince1970: 0)
        )
        #expect(asleep.notice?.hasPrefix("Asleep in case") == true)
        #expect(asleep.notice?.contains("last seen") == true)
        #expect(asleep.isLive == false)
    }

    @Test func theSameFailureReadsDifferentlyWithTheLidOpen() {
        let open = BudsModel(snapshot: .connected, link: .notFound)
        #expect(open.notice == "Buds not found")
    }

    @Test(arguments: [
        (BudsModel.Link.bluetoothOff, "Bluetooth is off"),
        (.permissionDenied, "Bluetooth permission needed"),
        (.linkLost, "Connection lost"),
        (.idle, "Not connected"),
        (.connecting, "Connecting…"),
    ])
    func everyFailureHasSomethingToSay(_ link: BudsModel.Link, _ expected: String) {
        #expect(BudsModel(snapshot: .connected, link: link).notice == expected)
    }

    @Test func everyStateButReadyLeavesNothingToWriteTo() {
        for link in [BudsModel.Link.idle, .connecting, .notFound, .linkLost, .bluetoothOff, .permissionDenied, .linkLost] {
            #expect(BudsModel(snapshot: .connected, link: link).isLive == false)
        }
    }

    @Test func newProfilesAreNumberedInOrder() {
        let model = connected()
        model.addProfile()
        model.addProfile()
        #expect(model.profiles.suffix(2).map(\.name) == ["Custom 1", "Custom 2"])
    }

    @Test func theLastProfileCannotBeDeleted() {
        let model = connected()
        while model.profiles.count > 1 { model.delete(model.profiles[1]) }
        model.delete(model.profiles[0])
        #expect(model.profiles.count == 1)
    }

    @Test func deletingAProfileInUseRepointsBothBuds() {
        let model = connected()
        model.addProfile()
        let custom = model.profiles[1]
        model.leftProfileID = custom.id
        model.rightProfileID = custom.id
        model.delete(custom)
        #expect(model.leftProfileID == model.profiles[0].id)
        #expect(model.rightProfileID == model.profiles[0].id)
    }

    @Test func deletingAnUnusedProfileLeavesTheSelection() {
        let model = connected()
        model.addProfile()
        let selected = model.leftProfileID
        model.delete(model.profiles[1])
        #expect(model.leftProfileID == selected)
    }
}
