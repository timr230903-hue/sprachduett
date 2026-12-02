import XCTest

/// Rauchtests: Onboarding, erste Lektion, Duett mit simuliertem Partner.
@MainActor
final class SmokeUITests: XCTestCase {
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uitest"] + extra
        app.launch()
        return app
    }

    func testOnboardingLeadsToPath() {
        let app = launch()
        let start = app.buttons["onboarding.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        start.tap()
        let name = app.textFields["onboarding.name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Ben")
        app.buttons["onboarding.next"].firstMatch.tap()
        app.buttons["onboarding.next"].firstMatch.tap() // Figur
        app.buttons["onboarding.next"].firstMatch.tap() // Ziel
        let later = app.buttons["onboarding.later"]
        XCTAssertTrue(later.waitForExistence(timeout: 5))
        later.tap()
        XCTAssertTrue(app.buttons["lesson.u01-l1"].waitForExistence(timeout: 10))
    }

    func testFirstLessonCanBePlayedToTheEnd() {
        let app = launch(["-skipOnboarding"])
        let lesson = app.buttons["lesson.u01-l1"]
        XCTAssertTrue(lesson.waitForExistence(timeout: 15))
        lesson.tap()
        var steps = 0
        while steps < 80 {
            steps += 1
            if app.buttons["summary.done"].exists { break }
            if app.buttons["flashcard.next"].exists {
                app.buttons["flashcard.next"].tap()
            } else if app.buttons["option.0"].exists {
                app.buttons["option.0"].tap()
            } else if app.buttons["tile.0"].exists {
                var i = 0
                while app.buttons["tile.\(i)"].exists {
                    app.buttons["tile.\(i)"].tap()
                    i += 1
                }
                if app.buttons["wordorder.check"].exists { app.buttons["wordorder.check"].tap() }
            }
            let next = app.buttons["feedback.continue"]
            if next.waitForExistence(timeout: 2) {
                // Direkter Tipp auf die Mitte: der Button sitzt in einem safeAreaInset ohne Scroll-Container.
                next.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            }
        }
        XCTAssertTrue(app.buttons["summary.done"].waitForExistence(timeout: 5), "Lektion wurde nicht beendet")
        app.buttons["summary.done"].tap()
        XCTAssertTrue(app.buttons["lesson.u01-l2"].waitForExistence(timeout: 5))
    }

    func testDuettWithSimulatedPartner() {
        let app = launch(["-skipOnboarding", "-simulatedPartner"])
        app.tabBars.buttons.element(boundBy: 1).tap()
        let nudge = app.buttons["duett.nudge"]
        XCTAssertTrue(nudge.waitForExistence(timeout: 20), "Simulierter Partner sollte erscheinen")
        nudge.tap()
        XCTAssertTrue(app.buttons["duel.new"].exists)
    }
}
