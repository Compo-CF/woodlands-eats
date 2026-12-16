import XCTest

/// 3.2 (215) was rejected 2.1 "crashed after the initial launch". This walks the path an App Review
/// tester takes on a fresh install (terms, onboarding, permission prompts, every tab, search,
/// ranking to a rank-up, background/foreground) and fails the moment the app stops running.
final class ReviewerFlowUITests: XCTestCase {
    let app = XCUIApplication()
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        continueAfterFailure = false
        // Start on Browse, never the Map: ~4,700 map pins time out XCUITest's UI snapshots.
        app.launchArguments += ["-UITestStartTab", "browse"]
    }

    private func alive(_ step: String, file: StaticString = #filePath, line: UInt = #line) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = step; shot.lifetime = .keepAlways; add(shot)
        XCTAssertEqual(app.state, .runningForeground, "app not running after: \(step)", file: file, line: line)
    }

    /// Accept any system permission alert (location, notifications, tracking).
    private func allowSystemAlerts() {
        for label in ["Allow While Using App", "Allow", "Allow Once", "OK"] {
            let b = springboard.buttons[label]
            if b.waitForExistence(timeout: 1.5) { b.tap() }
        }
    }

    @discardableResult
    private func tap(_ q: XCUIElementQuery, _ label: String, timeout: TimeInterval = 6) -> Bool {
        let e = q[label]
        guard e.waitForExistence(timeout: timeout) else { return false }
        if e.isHittable { e.tap() } else { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        return true
    }

    func testFreshInstallReviewerFlow() throws {
        app.launch()
        alive("launch")
        allowSystemAlerts()

        XCTAssertTrue(tap(app.buttons, "I Agree", timeout: 20), "terms screen not shown")
        sleep(2); alive("after I Agree"); allowSystemAlerts()

        for label in ["Continue", "Continue", "Enable location", "Not now", "Maybe later"] {
            if tap(app.buttons, label, timeout: 4) { sleep(1); allowSystemAlerts(); alive("onboarding: \(label)") }
        }
        tap(app.buttons, "Skip", timeout: 2)
        sleep(8); allowSystemAlerts(); alive("main UI")
        // In-app explainer alerts (notifications nudge, etc.).
        for label in ["Not now", "Maybe later", "Yes", "Allow"] {
            if tap(app.buttons, label, timeout: 1) { allowSystemAlerts() }
        }

        for tab in ["Browse", "My Tiers", "Community", "Profile"] {   // never Map (see setUp)
            if tap(app.tabBars.buttons, tab, timeout: 5) || tap(app.buttons, tab, timeout: 2) {
                sleep(3); allowSystemAlerts(); alive("tab \(tab)")
            }
        }

        // Browse + search + open + rank.
        tap(app.tabBars.buttons, "Browse", timeout: 5) || tap(app.buttons, "Browse", timeout: 2)
        sleep(2)
        let field = app.searchFields.firstMatch.exists ? app.searchFields.firstMatch : app.textFields.firstMatch
        if field.waitForExistence(timeout: 5) {
            field.tap(); field.typeText("chuys"); sleep(2); alive("search chuys")
            if let clear = app.buttons.matching(identifier: "Clear text").allElementsBoundByIndex.first, clear.exists { clear.tap() }
            app.typeText(XCUIKeyboardKey.return.rawValue)
        }
        sleep(1)

        var ranked = 0
        for i in 0..<10 where ranked < 6 {
            let cells = app.cells
            guard cells.count > i else { break }
            let cell = cells.element(boundBy: i)
            guard cell.exists, cell.isHittable else { continue }
            cell.tap(); sleep(2); alive("open row \(i)")
            let s = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "S tier")).firstMatch
            if s.waitForExistence(timeout: 5) {
                s.tap(); ranked += 1; sleep(2); allowSystemAlerts(); alive("ranked S #\(ranked)")
                // Rank-up celebration sheet / review prompt.
                for label in ["Continue", "Done", "Nice!", "Close", "Not Now"] {
                    if tap(app.buttons, label, timeout: 1) { sleep(1) }
                }
            }
            if app.navigationBars.buttons.firstMatch.exists { app.navigationBars.buttons.firstMatch.tap() }
            else { app.swipeDown() }
            sleep(1); alive("back from row \(i)")
        }

        // Background + foreground: catalog refresh, New in Town ingest, notification reschedule.
        XCUIDevice.shared.press(.home); sleep(3)
        app.activate(); sleep(10); allowSystemAlerts(); alive("foreground")

        for tab in ["My Tiers", "Community", "Profile", "Browse"] {
            if tap(app.tabBars.buttons, tab, timeout: 5) { sleep(3); alive("tab \(tab) again") }
        }

        // Second cold launch.
        app.terminate(); app.launch(); sleep(10); allowSystemAlerts(); alive("relaunch")
    }
}
