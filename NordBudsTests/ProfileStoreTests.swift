import Foundation
import Testing

@testable import NordBuds

@Suite("Gesture profile library on disk")
struct ProfileStoreTests {
    /// A file of its own per test; the real library is never touched.
    private func tempStore() -> ProfileStore {
        ProfileStore(url: FileManager.default.temporaryDirectory
            .appending(path: "NordBuds-profiles-\(UUID().uuidString).json"))
    }

    @Test("a library survives a save and a load, names and rows intact")
    func roundTrips() {
        let store = tempStore()
        let left = GestureProfile(name: "Travel", actions: BudsSnapshot.leftActions)
        let right = GestureProfile(name: "Desk", actions: BudsSnapshot.rightActions)
        store.save([left, right])

        let loaded = store.load()
        #expect(loaded.map(\.name) == ["Travel", "Desk"])
        #expect(loaded.map { $0.steps.map(\.action) } == [left.steps.map(\.action), right.steps.map(\.action)])
    }

    @Test("no file, no library — a first run starts empty rather than guessing")
    func missingFileLoadsEmpty() {
        #expect(tempStore().load().isEmpty)
    }

    @Test("a profile with a row this firmware does not explain is dropped, not renamed")
    func dropsUnknownCodes() throws {
        let store = tempStore()
        let url = try #require(store.url)
        let codes = BudsSnapshot.leftActions.map(\.code)
        struct Entry: Encodable {
            var name: String
            var codes: [UInt8]
        }
        let data = try JSONEncoder().encode([
            Entry(name: "Kept", codes: codes),
            Entry(name: "Broken", codes: [0, 1, 2, 3, 250]),
        ])
        try data.write(to: url)

        #expect(store.load().map(\.name) == ["Kept"])
    }

    @Test("round-tripping through the store keeps every action exactly")
    func keepsEveryAction() {
        let store = tempStore()
        let all = BudsSnapshot.Action.allCases
        store.save([GestureProfile(name: "Every action", actions: Array(all.prefix(5)))])
        #expect(store.load().first?.steps.map(\.action) == Array(all.prefix(5)))
    }
}

@MainActor
@Suite("The library is written when it changes")
struct ProfileStoreWriteTests {
    private func model() -> (BudsModel, ProfileStore) {
        let store = ProfileStore(url: FileManager.default.temporaryDirectory
            .appending(path: "NordBuds-model-\(UUID().uuidString).json"))
        return (BudsModel(snapshot: .connected, store: store), store)
    }

    @Test("renaming a profile reaches the file without a write to the buds")
    func renameSaves() {
        let (model, store) = model()
        model.profiles[0].name = "Travel"
        #expect(store.load().first?.name == "Travel")
    }

    @Test("delete and add both land in the file")
    func addAndDeleteSave() {
        let (model, store) = model()
        model.addProfile()
        #expect(store.load().count == model.profiles.count)
        model.delete(model.profiles[0])
        #expect(store.load().map(\.name) == model.profiles.map(\.name))
    }

    @Test("a saved library is what a fresh model starts with")
    func freshModelLoadsSavedLibrary() {
        let (model, store) = model()
        model.profiles[0].name = "Travel"
        let reopened = BudsModel(snapshot: .connected, store: store)
        #expect(reopened.profiles.map(\.name) == model.profiles.map(\.name))
        #expect(reopened.libraryIsStandIn == false)
    }
}
