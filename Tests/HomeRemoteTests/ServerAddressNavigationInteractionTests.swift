import XCTest
import UIKit

@MainActor
final class ServerAddressNavigationInteractionTests: XCTestCase {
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
        }
        app.terminate()
        app = nil
        super.tearDown()
    }

    func testSingleSignInOpensAddressEditorDirectly() {
        launch(multiple: false)
        activate(app.buttons["manageServerAddresses"])
        XCTAssertTrue(app.staticTexts["Signed in as Alice"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.staticTexts["Original server address"].exists)
        XCTAssertTrue(app.staticTexts["https://media.example.test"].exists)
        XCTAssertTrue(app.staticTexts["Jellyfin"].exists)
        XCTAssertFalse(app.buttons["Alice"].exists)
        XCTAssertTrue(app.buttons["closeServerAddresses"].hasFocus, app.debugDescription)
        capture("single-sign-in-editor")
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(app.buttons["manageServerAddresses"].waitForExistence(timeout: 5))
    }

    func testMultipleSignInsAreChosenOnlyAfterTheExplicitAddressAction() {
        launch(multiple: true)
        XCTAssertFalse(app.buttons["Alice"].exists)
        XCTAssertFalse(app.buttons["Bob"].exists)
        capture("address-management-entry")
        activate(app.buttons["manageServerAddresses"])
        let bob = app.buttons["Bob"].firstMatch
        XCTAssertTrue(bob.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(
            app.sheets["Choose a sign-in"].exists || app.staticTexts["Choose a sign-in"].exists,
            app.debugDescription
        )
        capture("sign-in-chooser")
        activate(bob)
        XCTAssertTrue(app.staticTexts["Signed in as Bob"].waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(app.staticTexts["Signed in as Alice"].exists)
        capture("selected-sign-in-editor")
    }

    func testLongPlexAddressAndConfirmedRemoval() {
        launch(multiple: false, arguments: ["--plex-addresses"])
        activate(app.buttons["manageServerAddresses"])
        XCTAssertTrue(app.staticTexts["Plex"].waitForExistence(timeout: 5), app.debugDescription)
        let original = app.staticTexts["https://192-168-68-71.0123456789abcdef0123456789abcdef.plex.direct:32400"]
        let alternate = app.staticTexts["https://media.example.test/plex"]
        XCTAssertTrue(original.exists)
        XCTAssertTrue(alternate.exists)
        capture("plex-addresses")
        activate(app.buttons["Remove"].firstMatch)
        let dialog = app.sheets["Remove this address?"]
        XCTAssertTrue(dialog.waitForExistence(timeout: 5), app.debugDescription)
        let cancel = dialog.buttons["Cancel"].firstMatch
        waitForFocus(cancel)
        activate(cancel)
        XCTAssertTrue(dialog.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(alternate.exists)
        waitForFocus(app.buttons["Remove"].firstMatch)
        activate(app.buttons["Remove"].firstMatch)
        XCTAssertTrue(dialog.waitForExistence(timeout: 5), app.debugDescription)
        activate(dialog.buttons["Remove"].firstMatch, movingRight: true)
        let removed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: alternate)
        XCTAssertEqual(XCTWaiter.wait(for: [removed], timeout: 5), .completed)
        XCTAssertTrue(original.exists)
    }

    func testLightAppearance() {
        launch(multiple: false, arguments: ["--light-addresses"])
        activate(app.buttons["manageServerAddresses"])
        XCTAssertTrue(app.staticTexts["Signed in as Alice"].waitForExistence(timeout: 5))
        capture("light-addresses")
    }


    private func launch(multiple: Bool, arguments: [String] = []) {
        app.launchArguments = ["--server-address-fixture", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchArguments += arguments
        if multiple { app.launchArguments.append("--multiple-address-signins") }
        app.launch()
        XCTAssertTrue(app.buttons["manageServerAddresses"].waitForExistence(timeout: 10), app.debugDescription)
    }

    private func activate(_ target: XCUIElement, movingRight: Bool = false) {
        for _ in 0..<8 {
            if target.hasFocus { break }
            XCUIRemote.shared.press(movingRight ? .right : .down)
        }
        XCTAssertTrue(target.hasFocus, app.debugDescription)
        XCUIRemote.shared.press(.select)
    }

    private func waitForFocus(_ target: XCUIElement) {
        let focused = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hasFocus == true"), object: target)
        XCTAssertEqual(XCTWaiter.wait(for: [focused], timeout: 5), .completed, app.debugDescription)
    }

    private func capture(_ name: String) {
        // Let native sheet and focus animations finish before retaining visual evidence.
        Thread.sleep(forTimeInterval: 1)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "server-addresses-\(name)"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
