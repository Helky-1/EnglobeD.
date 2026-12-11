import XCTest


@MainActor
final class LiveTVCategorySearchInteractionTests: XCTestCase {
    func testNativeGuideProgramMenuStartsTheSelectedArchive() {
        let app = launch(guideFirst: true)
        defer { app.terminate() }
        let current = app.buttons["Matchday Live"].firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 15))
        focus(current, in: app)
        XCUIRemote.shared.press(.select, forDuration: 1)
        let restart = app.cells.containing(.other, identifier: "Watch from Start").firstMatch
        XCTAssertTrue(restart.waitForExistence(timeout: 5), app.debugDescription)
        activate(restart, in: app)
        let player = app.descendants(matching: .any).matching(identifier: "category-search-playback").firstMatch
        XCTAssertEqual(XCTWaiter.wait(for: [
            XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Replay"), object: player)
        ], timeout: 10), .completed, app.debugDescription)
    }

    func testCategoryFocusHasCapsuleEndsWithoutChangingSelection() throws {
        let app = launch()
        defer { app.terminate() }
        let all = app.buttons["live-tv-sidebar-category-all"]
        XCTAssertTrue(all.waitForExistence(timeout: 15))
        focus(all, in: app)
        XCUIRemote.shared.press(.down)
        let next = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND identifier != %@ AND hasFocus == true",
            "live-tv-sidebar-category-", all.identifier
        )).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        XCTAssertTrue(all.isSelected)
        XCTAssertFalse(next.isSelected)

        let image = try XCTUnwrap(next.screenshot().image.cgImage)
        // Near the top of a capsule, both ends still show the dark sidebar.
        let strip = try XCTUnwrap(image.cropping(to: CGRect(
            x: 0, y: image.height / 12, width: image.width, height: 1
        )))
        var gray = [UInt8](repeating: 0, count: strip.width)
        try gray.withUnsafeMutableBytes { bytes in
            let context = try XCTUnwrap(CGContext(
                data: bytes.baseAddress, width: strip.width, height: 1, bitsPerComponent: 8,
                bytesPerRow: strip.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0
            ))
            context.draw(strip, in: CGRect(x: 0, y: 0, width: strip.width, height: 1))
        }
        let inset = image.height / 6
        let middle = Int(gray[strip.width / 2])
        XCTAssertGreaterThan(middle - Int(gray[inset]), 100)
        XCTAssertGreaterThan(middle - Int(gray[strip.width - 1 - inset]), 100)
    }

    func testSingleSourceMenuShowsItsNameAndAddSourceWithoutAll() {
        let app = launch(managedSourceSetup: true, disabledSource: true)
        defer { app.terminate() }
        let source = app.buttons["live-tv-source"]
        XCTAssertTrue(source.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertEqual(XCTWaiter.wait(for: [
            XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", "Sample TV"), object: source)
        ], timeout: 5), .completed, app.debugDescription)
        activate(source, in: app)
        let selected = sourceMenuItem("Sample TV", in: app)
        XCTAssertTrue(selected.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(sourceMenuItem("All", in: app).exists)
        XCTAssertFalse(sourceMenuItem("Paused TV", in: app).exists)
        capture("live-tv-single-source-menu", in: app)
        activate(selected, in: app)
        XCTAssertTrue(selected.waitForNonExistence(timeout: 5))
        waitForSourceFocus(in: app)
        XCTAssertEqual(source.value as? String, "Sample TV")
        activate(source, in: app)
        let add = sourceMenuItem("live-tv-add-source", in: app)
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        activate(add, in: app)
        let playlist = app.buttons["live-tv-add-playlist"]
        XCTAssertTrue(playlist.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["live-tv-add-server"].exists)
        activate(playlist, in: app)
        XCTAssertTrue(app.staticTexts["category-source-setup-request"].wait(
            for: \.label, toEqual: "playlist", timeout: 5
        ), app.debugDescription)
    }

    private func sourceMenuItem(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.cells.containing(.other, identifier: name).firstMatch
    }

    func testSidebarSourceMenuFiltersTheGuideAndRestoresRemoteFocus() {
        let app = launch(multipleSources: true)
        defer { app.terminate() }
        let source = app.buttons["live-tv-source"]
        let search = app.buttons["live-tv-search"]
        let allCategories = app.buttons["live-tv-sidebar-category-all"]
        XCTAssertTrue(allCategories.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(source.isHittable)
        XCTAssertLessThan(source.frame.maxY, search.frame.minY)
        XCTAssertEqual(source.value as? String, "All")
        focus(source, in: app)
        capture("live-tv-tv-source-sidebar", in: app)
        XCUIRemote.shared.press(.select)
        XCTAssertTrue(sourceMenuItem("Local TV", in: app).waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(sourceMenuItem("Paused TV", in: app).exists)
        capture("live-tv-tv-source-menu", in: app)
        activate(sourceMenuItem("Local TV", in: app), in: app)
        waitForSourceFocus(in: app)
        XCTAssertEqual(source.value as? String, "Local TV")
        XCTAssertTrue(channel("Local Sport", in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(channel("Arena One", in: app).exists)
        XCTAssertFalse(app.buttons["live-tv-sidebar-category-News"].exists)
        capture("live-tv-tv-source-local", in: app)

        activate(app.buttons["live-tv-sidebar-category-Music"], in: app)
        XCTAssertTrue(channel("Local Music", in: app).waitForExistence(timeout: 5))
        activate(source, in: app)
        XCTAssertTrue(sourceMenuItem("Sample TV", in: app).waitForExistence(timeout: 5))
        activate(sourceMenuItem("Sample TV", in: app), in: app)
        waitForSourceFocus(in: app)
        XCTAssertTrue(allCategories.isSelected, "An unavailable category must reset for the new provider.")
        XCTAssertTrue(channel("Daily News", in: app).waitForExistence(timeout: 5))

        let sports = app.buttons["live-tv-sidebar-category-Sports"]
        activate(sports, in: app)
        activate(source, in: app)
        XCTAssertTrue(sourceMenuItem("Local TV", in: app).waitForExistence(timeout: 5))
        activate(sourceMenuItem("Local TV", in: app), in: app)
        waitForSourceFocus(in: app)
        XCTAssertTrue(sports.isSelected, "A category shared by both providers must be retained.")
        XCTAssertTrue(channel("Local Sport", in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(channel("Local Music", in: app).exists)
        activate(source, in: app)
        XCTAssertTrue(sourceMenuItem("All", in: app).waitForExistence(timeout: 5))
        activate(sourceMenuItem("All", in: app), in: app)
        waitForSourceFocus(in: app)
        XCTAssertTrue(channel("Arena One", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(channel("Local Sport", in: app).exists)

        activate(source, in: app)
        XCTAssertTrue(sourceMenuItem("Local TV", in: app).waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.menu)
        waitForSourceFocus(in: app)
        XCTAssertEqual(source.value as? String, "All")
        XCUIRemote.shared.press(.down)
        XCTAssertTrue(search.wait(for: \.hasFocus, toEqual: true, timeout: 5))
        let sidebarGuideX = channel("Arena One", in: app).frame.minX
        XCUIRemote.shared.press(.right)
        XCTAssertTrue(app.buttons["live-tv-multiview-favorites"].wait(for: \.hasFocus, toEqual: true, timeout: 5))
        XCUIRemote.shared.press(.right)
        let manage = app.buttons["live-tv-manage-channels"]
        XCTAssertTrue(manage.wait(for: \.hasFocus, toEqual: true, timeout: 5))
        XCUIRemote.shared.press(.right)
        let guideFocus = NSPredicate { _, _ in
            self.containsFocus(self.channel("Arena One", in: app))
                || self.containsFocus(app.buttons["Matchday Live"].firstMatch)
        }
        XCTAssertEqual(XCTWaiter.wait(
            for: [XCTNSPredicateExpectation(predicate: guideFocus, object: nil)], timeout: 5
        ), .completed, app.debugDescription)
        XCTAssertTrue(source.waitForNonExistence(timeout: 5))
        XCTAssertFalse(sports.exists, "Guide focus must collapse the entire category pane.")
        XCTAssertGreaterThan(sidebarGuideX - channel("Arena One", in: app).frame.minX, 300)
        capture("live-tv-tv-source-guide-focus", in: app)
        if containsFocus(app.buttons["Matchday Live"].firstMatch) { XCUIRemote.shared.press(.left) }
        XCUIRemote.shared.press(.left)
        XCTAssertTrue(manage.wait(for: \.hasFocus, toEqual: true, timeout: 5),
                      "Returning from the guide must restore the last focused sidebar action.")
        XCTAssertTrue(source.isHittable)
        XCTAssertTrue(sports.isSelected)
        XCTAssertEqual(source.value as? String, "All")
        activate(source, in: app)
        XCTAssertTrue(sourceMenuItem("Local TV", in: app).waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.menu)
        waitForSourceFocus(in: app)
    }

    func testSidebarSourceMenuOpensExistingAddSourceChoices() {
        let app = launch(multipleSources: true, managedSourceSetup: true)
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["live-tv-sidebar-category-all"].waitForExistence(timeout: 15))
        activate(app.buttons["live-tv-source"], in: app)
        let add = sourceMenuItem("live-tv-add-source", in: app)
        XCTAssertTrue(add.waitForExistence(timeout: 5), app.debugDescription)
        activate(add, in: app)
        let playlist = app.buttons["live-tv-add-playlist"]
        XCTAssertTrue(playlist.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["live-tv-add-server"].exists)
        XCTAssertFalse(app.buttons["live-tv-import-playlist"].exists)
        capture("live-tv-tv-add-source", in: app)
        activate(playlist, in: app)
        XCTAssertTrue(app.staticTexts["category-source-setup-request"].wait(
            for: \.label, toEqual: "playlist", timeout: 5
        ), app.debugDescription)
    }

    private func waitForSourceFocus(in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let focused = NSPredicate { _, _ in self.containsFocus(app.buttons["live-tv-source"]) }
        XCTAssertEqual(XCTWaiter.wait(
            for: [XCTNSPredicateExpectation(predicate: focused, object: nil)], timeout: 5
        ), .completed, app.debugDescription, file: file, line: line)
    }

    func testPinnedNavigationWaitsForCategoryEntryAndStillAcceptsBack() {
        assertPinnedNavigationCategoryEntry()
    }

    func testPinnedNavigationCategoryEntryInRightToLeftLayout() {
        assertPinnedNavigationCategoryEntry(rightToLeft: true)
    }

    func testDeepCategoryReturnsFromNativeGuideWithoutMoving() {
        assertDeepCategoryGuideReturn()
    }

    func testDeepCategoryReturnsFromNativeGuideWithoutMovingInRightToLeftLayout() {
        assertDeepCategoryGuideReturn(rightToLeft: true)
    }

    func testSidebarIconActionsNavigateBesideSearch() {
        assertSidebarIconActions()
    }

    func testSidebarIconActionsNavigateBesideSearchInRightToLeftLayout() {
        assertSidebarIconActions(rightToLeft: true)
    }

    private func assertSidebarIconActions(rightToLeft: Bool = false) {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.thatcube.Plozz.FocusHost")
        app.launchArguments = [
            "--navigation-fixture", "--navigation-live-tv", "--navigation-short", "--navigation-guide",
            "-AppleLanguages", "(en)", "-AppleLocale", "en_US"
        ]
        if rightToLeft { app.launchArguments.append("--rtl") }
        app.launch()
        defer { app.terminate() }
        let leading: XCUIRemote.Button = rightToLeft ? .right : .left
        let trailing: XCUIRemote.Button = rightToLeft ? .left : .right
        let category = app.buttons["live-tv-sidebar-category-all"]
        XCTAssertTrue(category.wait(for: \.hasFocus, toEqual: true, timeout: 15))
        let search = app.buttons["live-tv-search"]
        let multiview = app.buttons["live-tv-multiview-favorites"]
        let manage = app.buttons["live-tv-manage-channels"]
        XCTAssertEqual(multiview.label, "Multiviews")
        XCTAssertEqual(manage.label, "Manage channels")
        for action in [multiview, manage] {
            XCTAssertEqual(action.frame.midY, search.frame.midY, accuracy: 1)
            XCTAssertEqual(action.frame.width, action.frame.height, accuracy: 1)
            XCTAssertGreaterThanOrEqual(action.frame.width, 44)
        }
        if rightToLeft {
            XCTAssertLessThan(manage.frame.maxX, multiview.frame.minX)
            XCTAssertLessThan(multiview.frame.maxX, search.frame.minX)
        } else {
            XCTAssertGreaterThan(manage.frame.minX, multiview.frame.maxX)
            XCTAssertGreaterThan(multiview.frame.minX, search.frame.maxX)
        }
        focus(search, in: app)
        for action in [multiview, manage] {
            XCUIRemote.shared.press(trailing)
            XCTAssertTrue(action.wait(for: \.hasFocus, toEqual: true, timeout: 5))
            let unexpectedExit = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                !category.exists || !action.hasFocus
            }, object: nil)
            unexpectedExit.isInverted = true
            XCTAssertEqual(XCTWaiter.wait(for: [unexpectedExit], timeout: 0.6), .completed,
                           "Focus must stay on the icon after the move; categories must remain open.")
            XCTAssertFalse(search.frame.intersects(multiview.frame))
            XCTAssertFalse(multiview.frame.intersects(manage.frame))
        }
        for action in [multiview, search] {
            XCUIRemote.shared.press(leading)
            XCTAssertTrue(action.wait(for: \.hasFocus, toEqual: true, timeout: 5))
        }
        assertPinnedNavigationRoundTrip(in: app, from: search, opening: leading, returning: trailing)
        for action in [multiview, manage] {
            XCUIRemote.shared.press(trailing)
            XCTAssertTrue(action.wait(for: \.hasFocus, toEqual: true, timeout: 5))
        }
        XCUIRemote.shared.press(.down)
        XCTAssertTrue(category.wait(for: \.hasFocus, toEqual: true, timeout: 5),
                      "One Down from Manage channels must enter the category list.")
        capture("live-tv-sidebar-icon-actions", in: app)
    }

    private func assertDeepCategoryGuideReturn(rightToLeft: Bool = false) {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.thatcube.Plozz.FocusHost")
        app.launchArguments = [
            "--navigation-fixture", "--navigation-live-tv", "--navigation-short", "--navigation-guide",
            "--category-scroll-content", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"
        ]
        if rightToLeft { app.launchArguments.append("--rtl") }
        app.launch()
        defer { app.terminate() }
        let leading: XCUIRemote.Button = rightToLeft ? .right : .left
        let trailing: XCUIRemote.Button = rightToLeft ? .left : .right
        let all = app.buttons["live-tv-sidebar-category-all"]
        XCTAssertTrue(all.wait(for: \.hasFocus, toEqual: true, timeout: 15), app.debugDescription)
        let navigationFrame = app.buttons["Navigation"].frame
        if rightToLeft {
            XCTAssertLessThan(all.frame.maxX, navigationFrame.minX)
        } else {
            XCTAssertGreaterThan(all.frame.minX, navigationFrame.maxX)
        }
        assertPinnedNavigationRoundTrip(
            in: app, from: all, opening: leading, returning: trailing
        )
        for index in 1...20 {
            XCUIRemote.shared.press(.down)
            let category = app.buttons["live-tv-sidebar-category-Category \(String(format: "%02d", index))"]
            XCTAssertTrue(category.wait(for: \.hasFocus, toEqual: true, timeout: 5))
        }
        let category = app.buttons["live-tv-sidebar-category-Category 20"]
        let focusedStation = app.buttons.matching(NSPredicate(
            format: "hasFocus == true AND identifier BEGINSWITH %@ AND NOT identifier BEGINSWITH %@",
            "live-tv-channel-", "live-tv-channel-content-"
        )).firstMatch
        let focusedGuideControl = app.buttons.matching(NSPredicate(
            format: "hasFocus == true AND (identifier BEGINSWITH %@ OR identifier BEGINSWITH %@)",
            "live-tv-channel-", "live-tv-program-"
        )).firstMatch
        for _ in 0..<3 {
            let before = category.frame
            XCUIRemote.shared.press(trailing)
            XCTAssertTrue(category.waitForNonExistence(timeout: 5))
            XCTAssertTrue(focusedGuideControl.waitForExistence(timeout: 5), app.debugDescription)
            if !focusedStation.exists {
                let viewport = app.collectionViews.scrollViews.containing(.button, identifier: focusedGuideControl.identifier).firstMatch
                XCTAssertTrue(viewport.frame.intersects(focusedGuideControl.frame),
                              "The focused programme must remain visible when the sidebar collapses.")
                XCUIRemote.shared.press(leading)
                XCTAssertTrue(focusedStation.waitForExistence(timeout: 5), app.debugDescription)
            }
            XCUIRemote.shared.press(leading)
            XCTAssertTrue(category.wait(for: \.hasFocus, toEqual: true, timeout: 5),
                          "One leading-edge press must leave the native guide and focus the remembered deep category.")
            XCTAssertEqual(category.frame.minY, before.minY, accuracy: 1)
            XCTAssertFalse(app.buttons["Navigation"].isEnabled)
            assertPinnedNavigationRoundTrip(in: app, from: category, opening: leading, returning: trailing)
        }
        XCUIRemote.shared.press(.down)
        XCTAssertTrue(app.buttons["live-tv-sidebar-category-Category 21"].wait(for: \.hasFocus, toEqual: true, timeout: 5),
                      "The completed handoff must not steal ordinary category navigation.")
        capture("deep-category-native-guide-return", in: app)
    }

    private func assertPinnedNavigationRoundTrip(
        in app: XCUIApplication, from control: XCUIElement,
        opening: XCUIRemote.Button, returning: XCUIRemote.Button
    ) {
        let before = control.frame
        XCUIRemote.shared.press(opening)
        func assertNavigationFocus(_ title: String) {
            let focused = app.buttons.matching(NSPredicate(
                format: "label BEGINSWITH %@ AND hasFocus == true", title
            )).firstMatch
            XCTAssertTrue(focused.waitForExistence(timeout: 5), app.debugDescription)
        }
        assertNavigationFocus("Live TV")
        XCUIRemote.shared.press(.up)
        assertNavigationFocus("Library 1")
        XCUIRemote.shared.press(.down)
        assertNavigationFocus("Live TV")
        XCUIRemote.shared.press(returning)
        XCTAssertTrue(control.wait(for: \.hasFocus, toEqual: true, timeout: 5))
        XCTAssertEqual(control.frame.minY, before.minY, accuracy: 1)
    }

    private func assertPinnedNavigationCategoryEntry(rightToLeft: Bool = false) {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.thatcube.Plozz.FocusHost")
        app.launchArguments = [
            "--navigation-fixture", "--navigation-live-tv", "--navigation-short", "--navigation-guide",
            "--category-search-guide-first", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"
        ]
        if rightToLeft {
            app.launchArguments.append("--rtl")
        }
        app.launch()
        defer { app.terminate() }
        let categories = app.buttons["live-tv-sidebar-category-all"]
        let navigation = app.buttons["Navigation"]
        let leading: XCUIRemote.Button = rightToLeft ? .right : .left
        let trailing: XCUIRemote.Button = rightToLeft ? .left : .right
        XCTAssertTrue(channel("Arena One", in: app).waitForExistence(timeout: 15))

        for iteration in 0..<4 {
            let guide = NSPredicate { _, _ in
                self.containsFocus(self.channel("Arena One", in: app))
                    || self.containsFocus(app.buttons["Matchday Live"].firstMatch)
            }
            XCTAssertEqual(XCTWaiter.wait(
                for: [XCTNSPredicateExpectation(predicate: guide, object: nil)], timeout: 5
            ), .completed, app.debugDescription)
            XCTAssertTrue(categories.waitForNonExistence(timeout: 5),
                          "Begin each handoff with the category pane collapsed.")
            if iteration == 0 || iteration == 3 {
                XCUIRemote.shared.press(.menu)
            } else {
                if containsFocus(app.buttons["Matchday Live"].firstMatch) {
                    XCUIRemote.shared.press(leading)
                }
                if iteration == 1 {
                    XCUIRemote.shared.press(leading, forDuration: 0.4)
                } else {
                    XCUIRemote.shared.press(leading)
                }
            }
            XCTAssertTrue(categories.wait(for: \.hasFocus, toEqual: true, timeout: 5),
                          "One Back or leading-edge press must reveal and focus categories. \(app.debugDescription)")
            XCTAssertFalse(navigation.isEnabled, "Opening categories must not expand pinned navigation.")
            if iteration == 3 { break }
            capture("pinned-navigation-stays-collapsed-at-categories", in: app)
            assertPinnedNavigationRoundTrip(
                in: app, from: categories, opening: iteration == 1 ? .menu : leading, returning: trailing
            )
            XCUIRemote.shared.press(trailing)
        }
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(navigation.wait(for: \.isEnabled, toEqual: true, timeout: 5),
                      "Back must retain the guide-to-controls-to-navigation path.")
    }


    func testCategoryEntryRetainsConnectionRecoveryActions() {
        let app = launch(failsLoading: true)
        defer { app.terminate() }
        XCTAssertTrue(app.staticTexts["Channels unavailable"].waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(app.buttons["Retry"].exists)
        XCTAssertTrue(app.buttons["TV Sources"].exists)
        XCTAssertFalse(app.otherElements["category-search-playback"].exists)
        XCTAssertFalse(app.buttons["live-tv-category-all"].exists)
    }

    func testCategoryFirstBrowsingUsesGridOrSidebarAndShowsChannelCounts() {
        let app = launch()
        defer { app.terminate() }
        let sidebar = app.buttons["live-tv-sidebar-category-Sports"]
        let tile = app.buttons["live-tv-browse-category-Sports"]
        let ready = NSPredicate { _, _ in sidebar.exists || tile.exists }
        XCTAssertEqual(XCTWaiter.wait(
            for: [XCTNSPredicateExpectation(predicate: ready, object: nil)], timeout: 15
        ), .completed, app.debugDescription)
        let usesSidebar = sidebar.exists
        let sports = usesSidebar ? sidebar : tile
        XCTAssertEqual(sports.value as? String, "2 channels")
        let originalX = usesSidebar ? sidebar.frame.minX : 0
        if !usesSidebar {
            XCTAssertFalse(channel("Arena One", in: app).exists)
        }
        capture("category-browser", in: app)
        activate(sports, in: app)
        XCTAssertTrue(channel("World Arena", in: app).waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(channel("Arena One", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(channel("Stadium Live", in: app).exists)
        XCTAssertFalse(channel("Daily News", in: app).exists)
        capture("category-browser-guide", in: app)
        if usesSidebar {
            XCTAssertTrue(sidebar.exists)
            XCTAssertEqual(sidebar.frame.minX, originalX, accuracy: 1)
            XCTAssertLessThan(sidebar.frame.maxX, channel("Arena One", in: app).frame.minX)
        } else {
        }
        XCTAssertFalse(app.otherElements["category-search-playback"].exists)
    }

    func testCategoryAndChannelResultsOpenTheSelectedCategoryWithoutPlayback() {
        let app = launchSearch()
        defer { app.terminate() }
        let field = searchField(in: app)
        field.typeText("sports")
        let category = app.buttons["live-tv-search-category-International Sports"]
        XCTAssertTrue(category.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(app.buttons["live-tv-search-category-Sports"].exists)
        XCTAssertFalse(app.buttons["live-tv-search-category-Entertainment"].exists)
        XCTAssertTrue(channel("Arena One", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(channel("Sports Report", in: app).exists)
        focus(category, in: app)
        XCUIRemote.shared.press(.down)
        let firstRowFocused = NSPredicate { _, _ in
            self.containsFocus(self.channel("Arena One", in: app))
                || self.containsFocus(app.buttons["Matchday Live"].firstMatch)
        }
        XCTAssertEqual(XCTWaiter.wait(
            for: [XCTNSPredicateExpectation(predicate: firstRowFocused, object: nil)], timeout: 5
        ), .completed, app.debugDescription)
        focus(category, in: app)
        capture("category-search-results", in: app)
        activate(category, in: app)
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), app.debugDescription)
        let world = channel("World Arena", in: app)
        XCTAssertTrue(world.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertFalse(channel("Arena One", in: app).exists)
        XCTAssertFalse(channel("Sports Report", in: app).exists)
        XCTAssertFalse(app.otherElements["category-search-playback"].exists)
        let guideFocused = NSPredicate { _, _ in
            self.containsFocus(world) || self.containsFocus(app.buttons["World Sports"].firstMatch)
        }
        XCTAssertEqual(XCTWaiter.wait(
            for: [XCTNSPredicateExpectation(predicate: guideFocused, object: nil)], timeout: 5
        ), .completed, app.debugDescription)
        capture("category-search-selected-guide", in: app)
    }

    func testBackFromSearchPreservesTheUnfilteredGuide() {
        let app = launchSearch(guideFirst: true)
        defer { app.terminate() }
        let field = searchField(in: app)
        field.typeText("sports")
        XCTAssertTrue(app.buttons["live-tv-search-category-Sports"].waitForExistence(timeout: 5))
        XCUIRemote.shared.press(.menu)
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue(channel("Daily News", in: app).waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["live-tv-search-category-Sports"].exists)
        XCTAssertTrue(app.buttons["live-tv-search"].wait(for: \.hasFocus, toEqual: true, timeout: 5),
                      "Back must close Search and restore its sidebar control, not enter the guide.")
    }

    private func launch(
        guideFirst: Bool = false, failsLoading: Bool = false, orientation: String = "auto",
        lightAppearance: Bool = false, dimVideo: Bool = false, multipleSources: Bool = false,
        longSourceName: Bool = false, playbackUnavailable: Bool = false, managedSourceSetup: Bool = false,
        scrollContent: Bool = false, disabledSource: Bool = false
    ) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: "com.thatcube.Plozz.FocusHost")
        app.launchArguments = ["--category-search-fixture", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchArguments.append("--category-preview-\(orientation)")
        if guideFirst { app.launchArguments.append("--category-search-guide-first") }
        if failsLoading { app.launchArguments.append("--category-search-failure") }
        if lightAppearance { app.launchArguments.append("--category-preview-light") }
        if dimVideo { app.launchArguments.append("--category-preview-dim") }
        if multipleSources { app.launchArguments.append("--category-multiple-sources") }
        if longSourceName { app.launchArguments.append("--category-long-source-name") }
        if playbackUnavailable { app.launchArguments.append("--category-playback-unavailable") }
        if managedSourceSetup { app.launchArguments.append("--category-managed-source-setup") }
        if scrollContent { app.launchArguments.append("--category-scroll-content") }
        if disabledSource { app.launchArguments.append("--category-disabled-source") }
        app.launch()
        return app
    }

    private func launchSearch(guideFirst: Bool = false) -> XCUIApplication {
        let app = launch(guideFirst: guideFirst)
        let search = app.buttons["live-tv-search"]
        XCTAssertTrue(channel("Arena One", in: app).waitForExistence(timeout: 15), app.debugDescription)
        if guideFirst {
            let categories = app.buttons["live-tv-sidebar-category-all"]
            for _ in 0..<3 where !containsFocus(categories) { XCUIRemote.shared.press(.left) }
            XCTAssertTrue(containsFocus(categories), app.debugDescription)
        }
        XCTAssertTrue(search.waitForExistence(timeout: 15), app.debugDescription)
        activate(search, in: app)
        XCTAssertTrue(searchField(in: app).waitForExistence(timeout: 5), app.debugDescription)
        return app
    }


    private func searchField(in app: XCUIApplication) -> XCUIElement {
        app.searchFields.firstMatch
    }

    private func channel(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label CONTAINS %@",
            "live-tv-channel-channels-", name
        )).firstMatch
    }

    private func activate(_ target: XCUIElement, in app: XCUIApplication) {
        focus(target, in: app)
        XCUIRemote.shared.press(.select)
    }

    private func containsFocus(_ target: XCUIElement) -> Bool {
        target.exists && (target.hasFocus || target.descendants(matching: .any)
            .matching(NSPredicate(format: "hasFocus == true")).firstMatch.exists)
    }

    private func focus(_ target: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<20 {
            if containsFocus(target) { return }
            let current = app.descendants(matching: .any).matching(NSPredicate(format: "hasFocus == true")).firstMatch
            if target.frame.midY > current.frame.maxY {
                XCUIRemote.shared.press(.down)
            } else if target.frame.midY < current.frame.minY {
                XCUIRemote.shared.press(.up)
            } else {
                XCUIRemote.shared.press(target.frame.midX < current.frame.midX ? .left : .right)
            }
        }
        XCTFail("Could not focus \(target.identifier)\n\(app.debugDescription)")
    }

    private func capture(_ name: String, in app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        for (index, screen) in XCUIScreen.screens.enumerated() where index > 0 {
            let display = XCTAttachment(screenshot: screen.screenshot())
            display.name = "\(name)-display-\(index)"
            display.lifetime = .keepAlways
            add(display)
        }
    }
}
