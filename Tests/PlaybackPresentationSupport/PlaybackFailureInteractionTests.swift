import XCTest

@MainActor
final class PlaybackFailureInteractionTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app = XCUIApplication(bundleIdentifier: "com.thatcube.Plozz.FocusHost")
    }

    override func tearDown() {
        if let testRun, testRun.failureCount > 0 {
            let tree = XCTAttachment(string: app.debugDescription)
            tree.lifetime = .keepAlways
            add(tree)
            capture("failure")
        }
        app.terminate()
        app = nil
        super.tearDown()
    }

    func testDetailsAreOptionalAndReturnToRetryAndBack() {
        launch(["--failure-light"])
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'http_status'")).firstMatch.exists)
        capture("summary")
        activate(app.buttons["playback-failure-details"])
        let report = app.descendants(matching: .any).matching(identifier: "playback-diagnostic-report").firstMatch
        XCTAssertTrue(report.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(report.label.contains("http_status=410"), report.label)
        XCTAssertTrue(report.label.contains("engine_failure=sourceRefused"))
        XCTAssertFalse(report.label.contains("expired"))
        capture("details")
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.buttons["playback-failure-details"].waitForExistence(timeout: 5))
        activate(app.buttons["playback-failure-retry"])
        XCTAssertTrue(app.staticTexts["Retried"].waitForExistence(timeout: 5))
        activate(app.buttons["player-failed-back"])
        XCTAssertTrue(app.staticTexts["failure-fixture-closed"].waitForExistence(timeout: 5))
    }

    func testLongCopyKeepsOnlyDetailsRetryAndBack() {
        launch(["--failure-long", "--failure-reduced"])
        let message = app.staticTexts["playback-failure-message"]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        XCTAssertLessThanOrEqual(message.frame.maxX, app.frame.maxX)
        XCTAssertGreaterThanOrEqual(message.frame.minX, app.frame.minX)
        XCTAssertEqual(app.buttons.count, 3, app.debugDescription)
        XCTAssertFalse(app.buttons["Playback options"].exists)
        XCTAssertFalse(app.buttons["player-failed-streaming-quality"].exists)
        capture("long-summary")
        activate(app.buttons["playback-failure-retry"])
        XCTAssertTrue(app.staticTexts["Retried"].waitForExistence(timeout: 5))
        activate(app.buttons["player-failed-back"])
        XCTAssertTrue(app.staticTexts["failure-fixture-closed"].waitForExistence(timeout: 5))
    }

    func testLiveFailureUsesTheSameDetailsAndNativeActions() {
        launch(["--failure-live", "--failure-reduced"])
        capture("live")
        activate(app.buttons["playback-failure-details"])
        let report = app.descendants(matching: .any).matching(identifier: "playback-diagnostic-report").firstMatch
        XCTAssertTrue(report.waitForExistence(timeout: 5))
        XCTAssertTrue(report.label.contains("failure=startupTimedOut"))
        capture("live-details")
    }


    private func launch(_ arguments: [String]) {
        app.launchArguments = ["--playback-failure-fixture", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"] + arguments
        app.launch()
        XCTAssertTrue(app.buttons["playback-failure-details"].waitForExistence(timeout: 10), app.debugDescription)
    }

    private func activate(_ target: XCUIElement) {
        XCTAssertTrue(target.waitForExistence(timeout: 5), app.debugDescription)
        for _ in 0..<12 {
            if hasFocus(target) { break }
            let focused = app.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true")).firstMatch
            let dx = target.frame.midX - focused.frame.midX
            let dy = target.frame.midY - focused.frame.midY
            XCUIRemote.shared.press(abs(dy) > abs(dx) ? (dy > 0 ? .down : .up) : (dx > 0 ? .right : .left))
        }
        XCTAssertTrue(hasFocus(target), app.debugDescription)
        XCUIRemote.shared.press(.select)
    }

    private func hasFocus(_ target: XCUIElement) -> Bool {
        target.hasFocus || target.descendants(matching: .any)
            .matching(NSPredicate(format: "hasFocus == true")).firstMatch.exists
    }

    private func capture(_ name: String) {
        let image = XCTAttachment(screenshot: app.screenshot())
        image.name = "playback-failure-\(name)"
        image.lifetime = .keepAlways
        add(image)
    }
}
