import XCTest

/// The main path a new person and an App Reviewer take, driven through the real UI on the simulator.
/// Every launch uses `-inMemory`, so nothing touches saved medicines.
final class MainPathUITests: XCTestCase {
    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// Welcome → START → + → an example label → ADD TO PILLBOX → the pill box → Settings → Test reminder.
    @MainActor
    func testNewPersonAddsAMedicineFromAnExampleLabel() {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemory"]
        app.launch()

        let start = app.buttons["START"]
        XCTAssertTrue(start.waitForExistence(timeout: 15), "The welcome screen should open on first launch")
        start.tap()
        allowPermissionPrompts()

        app.buttons["Add medication"].tap()
        // The simulator has no camera, so the scan page offers the example labels.
        let examples = app.buttons["Try an example label"]
        XCTAssertTrue(examples.waitForExistence(timeout: 10))
        examples.tapWhenSettled()
        app.buttons["Lisinopril 10 mg"].tap()

        let add = app.buttons["ADD TO PILLBOX"]
        XCTAssertTrue(add.waitForExistence(timeout: 30), "Reading the example label should reach the confirm page")
        // The name sits in an editable row, so match any element that shows it.
        XCTAssertTrue(app.descendants(matching: .any).containing(label: "Lisinopril").firstMatch.exists,
                      "The confirm page should show the name read from the label")
        add.tapWhenSettled()

        let done = app.buttons["DONE"]
        XCTAssertTrue(done.waitForExistence(timeout: 10))
        done.tapWhenSettled()
        XCTAssertTrue(app.buttons.starting(with: "Lisinopril").firstMatch.waitForExistence(timeout: 10),
                      "The new medicine should have a compartment in the pill box")

        app.buttons["Settings"].tap()
        let testReminder = app.buttons.starting(with: "Test reminder").firstMatch
        XCTAssertTrue(testReminder.waitForExistence(timeout: 10))
        // On smaller iPhones the row sits just above the tab bar, which would take the tap; scroll it up first.
        app.swipeUp()
        testReminder.tapWhenSettled()
        // Scheduling the first alarm can bring up the alarm permission prompt.
        allowPermissionPrompts()
        let scheduled = app.descendants(matching: .any).containing(label: "Set for 1 minute from now").firstMatch
        if !scheduled.waitForExistence(timeout: 10) { print(app.debugDescription) }
        XCTAssertTrue(scheduled.exists, "Test reminder should confirm it's set")
    }

    /// A due dose covers the screen until "I took it", which records it and closes the screen.
    @MainActor
    func testTakeScreenRecordsTheDose() {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemory", "-seedDemoData", "-screen", "take"]
        app.launch()

        let took = app.buttons.starting(with: "I took").firstMatch
        XCTAssertTrue(took.waitForExistence(timeout: 15), "The take screen should open")
        // The button exists while the screen is still sliding up, and a tap then is ignored.
        took.tapWhenSettled()
        XCTAssertTrue(took.waitForNonExistence(timeout: 10), "The take screen should close once the dose is recorded")
    }

    /// Accepts the alarm and notification prompts if this simulator hasn't answered them yet.
    private func allowPermissionPrompts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for _ in 0..<3 {
            let allow = springboard.buttons["Allow"]
            guard allow.waitForExistence(timeout: 4) else { return }
            allow.tap()
        }
    }
}

private extension XCUIElement {
    /// Taps once the element has stopped moving. SwiftUI ignores taps on a screen that's still sliding in
    /// or a list that's still scrolling, which made these tests fail now and then.
    func tapWhenSettled(timeout: TimeInterval = 5) {
        var last = frame
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            Thread.sleep(forTimeInterval: 0.3)
            let now = frame
            if now == last { break }
            last = now
        }
        tap()
    }
}

private extension XCUIElementQuery {
    func starting(with prefix: String) -> XCUIElementQuery {
        matching(NSPredicate(format: "label BEGINSWITH %@", prefix))
    }

    func containing(label text: String) -> XCUIElementQuery {
        matching(NSPredicate(format: "label CONTAINS %@", text))
    }
}
