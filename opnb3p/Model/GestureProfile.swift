import Foundation

/// One gesture, the action it fires, and what the factory table said.
///
/// A profile holds these five and nothing about a side: the side is where you
/// apply it.
struct GestureStep: Identifiable, Sendable {
    var id: BudsSnapshot.Gesture { gesture }
    var gesture: BudsSnapshot.Gesture
    var action: BudsSnapshot.Action
    var factoryAction: BudsSnapshot.Action

    var isChanged: Bool { action != factoryAction }
}

/// A named set of five gestures, applied to one bud at a time. The device stores a
/// whole table of ten rows, so applying a profile to the left bud rewrites the left
/// rows and writes the right rows back unchanged.
struct GestureProfile: Identifiable, Sendable {
    var id = UUID()
    var name: String
    var steps: [GestureStep]

    var changedCount: Int { steps.filter(\.isChanged).count }

    /// Five actions in `BudsSnapshot.Gesture.allCases` order.
    init(name: String, actions: [BudsSnapshot.Action]) {
        self.name = name
        self.steps = BudsSnapshot.Gesture.allCases.enumerated().map { index, gesture in
            GestureStep(
                gesture: gesture,
                action: actions[index],
                factoryAction: BudsSnapshot.factoryAction[gesture] ?? .none
            )
        }
    }
}
