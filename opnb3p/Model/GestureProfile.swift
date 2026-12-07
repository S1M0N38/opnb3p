import Foundation

/// One gesture and the action it fires.
///
/// A profile holds these five and nothing about a side: the side is where you
/// apply it.
struct GestureStep: Identifiable, Equatable, Sendable {
    var id: BudsSnapshot.Gesture { gesture }
    var gesture: BudsSnapshot.Gesture
    var action: BudsSnapshot.Action
}

/// A named set of five gestures, applied to one bud at a time. The device stores a
/// whole table of ten rows, so applying a profile to the left bud rewrites the left
/// rows and writes the right rows back unchanged.
struct GestureProfile: Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var steps: [GestureStep]

    /// Five actions in `BudsSnapshot.Gesture.allCases` order. `id` is kept when a read refreshes the
    /// rows, so the bud still points at the same profile.
    init(id: UUID = UUID(), name: String, actions: [BudsSnapshot.Action]) {
        self.id = id
        self.name = name
        self.steps = zip(BudsSnapshot.Gesture.allCases, actions).map {
            GestureStep(gesture: $0, action: $1)
        }
    }
}
