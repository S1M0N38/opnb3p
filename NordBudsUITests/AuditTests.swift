import XCTest

/// The audit lane: the real Accessibility Inspector checks, plus the identifier
/// sweep over the controls that exist in every state.
///
/// A UI test cannot be made invisible — it activates the app to drive it — so this
/// target runs as its own step, never alongside a manual check.
///
/// There is no screenshot test here. `XCUIElement.screenshot()` fails outright when
/// the window manager has parked the window offscreen, which made it a coin toss;
/// `make shot` captures the same window now that the shell has Screen Recording.
final class AuditTests: XCTestCase {
    /// Controls that exist in every state. Anything conditional (the add-device
    /// button hides once two hosts are linked) belongs to a named state, and gets
    /// its own test when the state catalog exists.
    private let alwaysPresent = [
        "toolbar.find-my-buds",
        "overview.profile.left",
        "overview.profile.right",
        "connection.dual",
        "sound.noise-control",
        "sound.game-mode",
        "sound.auto-play-pause",
        "sound.basswave",
        "sound.basswave.level",
        "sound.eq-preset",
        "gestures.add-profile",
    ]

    /// What the gate lets through, stated so a regression cannot hide behind it:
    /// - `8589934592` parent/child mismatch, always reported with no element:
    ///   SwiftUI's Form row hierarchy does not satisfy the inspector's tree rules.
    /// - `4294967296` action is missing, on pop-up and menu buttons only: both open
    ///   on `AXPress` (checked with `axctl`), so the inspector wants an action the
    ///   control does not need to expose. A toggle used to be in that set, and it
    ///   was a real bug: it could not be flipped from VoiceOver at all.
    /// - anything on an element with no identifier: window chrome and the Touch Bar,
    ///   which the app does not own. Our controls all carry an `AXID`.
    private func ignores(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        // Contrast on the link banner is the inspector reading the wrong pixels: SwiftUI reports the
        // notice's frame as 87 pt tall starting at the window's top edge, so the sample covers the
        // *unfocused* window's title bar. The banner itself measures 12.1:1 in a capture (background
        // 31,31,33 · text 221,221,221), well past the 4.5:1 the check wants.
        if issue.auditType.rawValue == 1, issue.element?.identifier == "link.notice" {
            return true
        }
        // Contrast on a disabled control: WCAG 1.4.3 exempts inactive components, and macOS dims them
        // by design. The whole form is disabled whenever the link is down, so without this the audit's
        // result depends on whether the buds happened to be awake.
        if issue.auditType.rawValue == 1, issue.element?.isEnabled == false {
            return true
        }
        switch issue.auditType.rawValue {
        case 8589934592:
            return true
        case 4294967296:
            let type = issue.element?.elementType
            return type == .popUpButton || type == .menuButton
        default:
            return issue.element?.identifier.isEmpty ?? false
        }
    }

    /// A launched app with no radio: the form renders enabled from the sample snapshot, so the audit
    /// measures the same controls on a runner as on a desk.
    private func launchFixture() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("--fixture")
        app.launch()
        return app
    }

    @MainActor
    func testAccessibilityAudit() throws {
        let app = launchFixture()
        try app.performAccessibilityAudit { issue in
            print("AUDIT \(issue.auditType.rawValue) :: \(issue.element?.debugDescription ?? "(no element)") :: \(issue.compactDescription)")
            return self.ignores(issue)
        }
    }

    @MainActor
    func testEveryControlKeepsItsIdentifier() {
        let app = launchFixture()
        for identifier in alwaysPresent {
            XCTAssertTrue(
                app.descendants(matching: .any)[identifier].waitForExistence(timeout: 5),
                "no control answers to \(identifier)"
            )
        }
    }
}
