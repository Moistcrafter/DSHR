import XCTest

final class ComposerToolbarTests: XCTestCase {
    @MainActor
    func testRunningConversationShowsOnlyItsTitle() {
        let app = XCUIApplication()
        app.launchArguments = ["--sidebar-fixture"]
        app.launch()
        let running = app.cells["thread-Review composer"]
        if !running.waitForExistence(timeout: 3) { app.cells["project-sloplang"].tap() }
        let title = running.staticTexts["Review composer"]
        let idleTitle = app.cells["thread-DSH remote"].staticTexts["DSH remote"]
        XCTAssertTrue(title.waitForExistence(timeout: 3))
        XCTAssertTrue(idleTitle.exists)
        XCTAssertEqual(title.frame.minX, idleTitle.frame.minX, accuracy: 0.5)
        XCTAssertFalse(running.staticTexts["Working"].exists)
    }

    @MainActor
    func testProjectsSidebar() {
        let app = XCUIApplication()
        app.launchArguments = ["--sidebar-fixture"]
        app.launch()

        let project = app.cells["project-sloplang"]
        let thread = app.cells["thread-DSH remote"]
        XCTAssertTrue(project.waitForExistence(timeout: 5))
        if !thread.exists { project.tap() }
        XCTAssertTrue(thread.waitForExistence(timeout: 3))
        project.tap()
        XCTAssertTrue(thread.waitForNonExistence(timeout: 3))
        project.tap()
        XCTAssertTrue(thread.waitForExistence(timeout: 3))

        thread.press(forDuration: 1)
        app.buttons["Pin"].tap()
        thread.press(forDuration: 1)
        XCTAssertTrue(app.buttons["Unpin"].exists)
        app.buttons["Archive"].tap()
        XCTAssertFalse(thread.exists)

        app.buttons["sidebar-archive"].tap()
        thread.press(forDuration: 1)
        app.buttons["Restore"].tap()
        thread.tap()
        XCTAssertTrue(app.navigationBars["DSH remote"].waitForExistence(timeout: 5))
        app.buttons["show-projects"].tap()
        let close = app.buttons["Close Projects"]
        XCTAssertTrue(close.waitForExistence(timeout: 3))
        XCTAssertTrue(thread.isSelected)
        XCTAssertGreaterThan(close.frame.width, 0)
        XCTAssertLessThan(close.frame.width, app.frame.width)
        let portraitDrawerWidth = app.frame.width - close.frame.width
        close.tap()
        XCTAssertTrue(app.navigationBars["DSH remote"].waitForExistence(timeout: 3))

        let chat = app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.5))
        let across = app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.5))
        chat.press(forDuration: 0.05, thenDragTo: across)
        XCTAssertTrue(close.waitForExistence(timeout: 3))
        let strip = close.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        strip.press(forDuration: 0.05, thenDragTo: left)
        XCTAssertTrue(app.navigationBars["DSH remote"].waitForExistence(timeout: 3))

        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let chatBar = app.navigationBars["DSH remote"]
        XCTAssertTrue(chatBar.waitForExistence(timeout: 3))
        let landscapeChatWidth = chatBar.frame.width
        XCTAssertGreaterThan(app.frame.width, app.frame.height)
        app.buttons["show-projects"].tap()
        XCTAssertTrue(close.waitForExistence(timeout: 3))
        XCTAssertEqual(app.frame.width - close.frame.width, portraitDrawerWidth, accuracy: 1)
        close.tap()
        XCTAssertTrue(chatBar.waitForExistence(timeout: 3))
        XCTAssertEqual(chatBar.frame.width, landscapeChatWidth, accuracy: 1)
    }

    @MainActor
    func testDSHTurnTimeline() {
        let app = XCUIApplication()
        app.launchArguments = ["--fixture-dsh-transcript"]
        app.launch()
        let thinking = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Thinking")).firstMatch
        XCTAssertTrue(thinking.waitForExistence(timeout: 5))
        let worked = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Worked for")).firstMatch
        XCTAssertTrue(worked.waitForExistence(timeout: 15))
        let markdown = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Streaming Markdown received.")).firstMatch
        XCTAssertTrue(markdown.waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["Copy Response"].exists)
        XCTAssertFalse(app.buttons["Branch in New Chat"].isEnabled)
        let changes = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Edited 1 file")).firstMatch
        XCTAssertTrue(changes.waitForExistence(timeout: 3))
        changes.tap()
        XCTAssertTrue(app.staticTexts["fixture.swift"].exists)
        changes.tap()
        XCTAssertTrue(app.staticTexts["fixture.swift"].waitForNonExistence(timeout: 3))
        worked.tap()
        let command = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Check fixture")).firstMatch
        XCTAssertTrue(command.waitForExistence(timeout: 3))
        command.tap()
        XCTAssertTrue(app.staticTexts["printf ready"].exists)
    }

    func testTranscriptDragDismissesKeyboard() {
        let app = XCUIApplication()
        app.launchArguments.append("--composer-fixture")
        app.launch()
        let field = app.descendants(matching: .any).matching(identifier: "messageBodyField").firstMatch
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        guard keyboard.waitForExistence(timeout: 5) else {
            XCTFail("The transcript gesture fixture requires the software keyboard")
            return
        }
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        start.press(forDuration: 0.05, thenDragTo: end)
        XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        XCTAssertEqual(field.frame.minY, 805 + 2.0 / 3, accuracy: 1.0 / 3)
    }

    @MainActor
    func testComposer() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments += ["--capture-composer"]
        app.launchArguments.append("--composer-fixture")
        app.launch()

        let addButton = app.buttons["add"]
        let message = app.descendants(matching: .any).matching(identifier: "messageBodyField").firstMatch
        let send = app.buttons["sendButton"]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        XCTAssertTrue(addButton.exists)
        XCTAssertFalse(send.exists)
        compare(addButton.frame, CGRect(x: 28, y: 806, width: 40, height: 40))
        compare(message.frame, CGRect(x: 91, y: 805 + 2.0 / 3, width: 238 + 2.0 / 3, height: 40 + 1.0 / 3))
        capture(app, "empty")

        message.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let keyboard = app.keyboards.firstMatch
        if keyboard.exists && keyboard.frame.height > 0 {
            XCTAssertLessThanOrEqual(message.frame.maxY, keyboard.frame.minY)
            compare(addButton.frame, CGRect(x: 16, y: message.frame.maxY - 40, width: 40, height: 40))
            XCTAssertEqual(message.frame.minX, 79, accuracy: 1.0 / 3)
            XCTAssertEqual(message.frame.width, 262 + 2.0 / 3, accuracy: 1.0 / 3)
        }
        message.typeText("hello from reference")
        XCTAssertTrue(app.textFields["messageBodyField"].exists)
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        compare(send.frame, CGRect(x: message.frame.maxX + 1.0 / 3,
                                  y: message.frame.minY + 19.0 / 3, width: 38, height: 28))
        capture(app, "typed")
        send.tap()
        XCTAssertFalse(send.exists)
        XCTAssertEqual(message.value as? String, "")
        XCTAssertEqual(message.placeholderValue, "iMessage")
        let sentMessage = app.cells.matching(identifier: "transcriptMessage")
            .matching(NSPredicate(format: "label == %@", "hello from reference")).firstMatch
        XCTAssertTrue(sentMessage.waitForExistence(timeout: 5))

        addButton.tap()
        let camera = app.cells.containing(.staticText, identifier: "Camera").firstMatch
        XCTAssertTrue(camera.waitForExistence(timeout: 5))
        XCTAssertTrue(keyboard.exists)
        XCTAssertEqual(camera.frame.minX, 28, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.minY, 302, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.width, 320, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.height, 66, accuracy: 1.0 / 3)
        capture(app, "menu")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
        XCTAssertFalse(camera.exists)

        addButton.tap()
        XCTAssertTrue(camera.waitForExistence(timeout: 5))
        camera.tap()
        XCTAssertTrue(camera.waitForNonExistence(timeout: 5))
    }

    @MainActor
    func testSendMenuPlacementKeyboardClosed() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments.append("--composer-fixture")
        app.launch()

        let addButton = app.buttons["add"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 5))
        addButton.tap()
        let camera = app.cells.containing(.staticText, identifier: "Camera").firstMatch
        XCTAssertTrue(camera.waitForExistence(timeout: 5))
        XCTAssertFalse(app.keyboards.firstMatch.exists)
        XCTAssertEqual(camera.frame.minX, 28, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.minY, 410 + 1.0 / 3, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.width, 320, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.height, 66, accuracy: 1.0 / 3)
        capture(app, "menu-closed")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
        XCTAssertFalse(camera.exists)
    }

    @MainActor
    func testSendMenuPlacementKeyboardOpen() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments.append("--composer-fixture")
        app.launch()

        let message = app.descendants(matching: .any).matching(identifier: "messageBodyField").firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        message.tap()
        let keyboard = app.keyboards.firstMatch
        XCTAssertTrue(keyboard.waitForExistence(timeout: 5))
        let addButton = app.buttons["add"]
        XCTAssertEqual(addButton.frame, CGRect(x: 16, y: 490, width: 40, height: 40))
        addButton.tap()
        let camera = app.cells.containing(.staticText, identifier: "Camera").firstMatch
        XCTAssertTrue(camera.waitForExistence(timeout: 5))
        XCTAssertTrue(keyboard.exists)
        XCTAssertEqual(camera.frame.minX, 28, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.minY, 302, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.width, 320, accuracy: 1.0 / 3)
        XCTAssertEqual(camera.frame.height, 66, accuracy: 1.0 / 3)
        capture(app, "menu-open")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.2)).tap()
        XCTAssertFalse(camera.exists)
        XCTAssertTrue(keyboard.exists)
    }

    @MainActor
    func testInsetMotionFixtureWindow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--fixture-context-message", "--inset-trace"]
        app.launchArguments.append("--composer-fixture")
        app.launch()

        let message = app.descendants(matching: .any).matching(identifier: "messageBodyField").firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        message.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 6)
        message.typeText("fixture motion")
        let send = app.buttons["sendButton"]
        XCTAssertTrue(send.waitForExistence(timeout: 3))
        send.tap()
        Thread.sleep(forTimeInterval: 3)
    }

    @MainActor
    func testInsetMotionWindow() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--inset-trace"]
        app.launchArguments.append("--composer-fixture")
        app.launch()

        let message = app.descendants(matching: .any).matching(identifier: "messageBodyField").firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        message.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 10)
        message.typeText("motion probe")
        let send = app.buttons["sendButton"]
        XCTAssertTrue(send.waitForExistence(timeout: 3))
        send.tap()
        Thread.sleep(forTimeInterval: 6)
    }

    @MainActor
    func testInsetSeededAWithInvalidation() {
        runSeededInset(disableInvalidation: false, label: "A-with")
    }

    @MainActor
    func testInsetSeededBWithoutInvalidation() {
        runSeededInset(disableInvalidation: true, label: "B-without")
    }

    @MainActor
    private func runSeededInset(disableInvalidation: Bool, label: String) {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--seed-inset-history", "--inset-trace"]
        if disableInvalidation {
            app.launchArguments.append("--disable-inset-layout-invalidation")
        }
        app.terminate()
        app.launchArguments.append("--composer-fixture")
        app.launch()

        let message = app.descendants(matching: .any).matching(identifier: "messageBodyField").firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        message.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 10)
        message.typeText("motion probe")
        let send = app.buttons["sendButton"]
        XCTAssertTrue(send.waitForExistence(timeout: 3))
        send.tap()
        Thread.sleep(forTimeInterval: 6)
        capture(app, "seeded-(label)-settled")
    }

    @MainActor
    func testComposerFitsMultilineDraft() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments.append("--composer-fixture")
        app.launch()

        let message = app.descendants(matching: .any).matching(identifier: "messageBodyField").firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        let addButton = app.buttons["add"]
        let send = app.buttons["sendButton"]
        message.tap()
        message.typeText("first line")
        XCTAssertTrue(send.exists)
        let singleLine = message.frame
        let singleLineAdd = addButton.frame
        let singleLineSend = send.frame
        message.typeText("\nsecond line\nthird line")
        XCTAssertEqual(message.value as? String, "first line\nsecond line\nthird line")
        XCTAssertGreaterThan(message.frame.height, singleLine.height)
        XCTAssertLessThan(message.frame.minY, singleLine.minY)
        compare(addButton.frame, singleLineAdd)
        compare(send.frame, singleLineSend)
        capture(app, "multiline")
        send.tap()
        XCTAssertTrue(send.waitForNonExistence(timeout: 5))
        XCTAssertEqual(message.value as? String, "")
        compare(message.frame, singleLine)
    }

    @MainActor
    func testControlledSendParity() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["--fixture-parity-message", "--inset-trace"]
        app.terminate()
        app.launchArguments.append("--composer-fixture")
        app.launch()

        let field = app.descendants(matching: .any).matching(identifier: "messageBodyField").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let firstBubble = app.cells.matching(identifier: "transcriptMessage").firstMatch
        XCTAssertTrue(firstBubble.waitForExistence(timeout: 5))
        XCTAssertEqual(firstBubble.frame.minY, 62, accuracy: 1.0 / 3)
        capture(app, "controlled-initial")

        field.tap()
        let keyboard = app.keyboards.firstMatch
        guard keyboard.waitForExistence(timeout: 5) else {
            XCTFail("The controlled parity fixture requires the software keyboard")
            return
        }
        XCTAssertEqual(firstBubble.frame.minY, 62, accuracy: 1.0 / 3)
        capture(app, "controlled-keyboard-open")

        field.typeText("tapback probe")
        let send = app.buttons["sendButton"]
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        capture(app, "controlled-typed")

        send.tap()
        capture(app, "controlled-sent-flight")
        Thread.sleep(forTimeInterval: 0.35)
        capture(app, "controlled-sent-mid")
        Thread.sleep(forTimeInterval: 1.0)
        capture(app, "controlled-sent-settled")

        let cells = app.cells.matching(identifier: "transcriptMessage")
            .matching(NSPredicate(format: "label CONTAINS %@", "tapback probe"))
        XCTAssertEqual(cells.count, 2)
        XCTAssertEqual(cells.element(boundBy: 0).frame.minY, 62, accuracy: 1.0 / 3)
        XCTAssertEqual(cells.element(boundBy: 1).frame.minY, 110, accuracy: 1.0 / 3)
        XCTAssertEqual(field.value as? String, "")
        XCTAssertEqual(field.frame.minY, 489.7, accuracy: 1.0 / 3)
        XCTAssertEqual(keyboard.frame.minY, 590, accuracy: 1.0 / 3)

        // Second send: matched two-to-three sequence for the live native trace.
        field.tap()
        field.typeText("tapback probe")
        XCTAssertTrue(send.waitForExistence(timeout: 5))
        capture(app, "controlled-second-typed")
        send.tap()
        capture(app, "controlled-second-flight")
        Thread.sleep(forTimeInterval: 0.35)
        capture(app, "controlled-second-mid")
        Thread.sleep(forTimeInterval: 1.0)
        capture(app, "controlled-second-settled")
        XCTAssertEqual(cells.count, 3)
        XCTAssertEqual(cells.element(boundBy: 2).frame.minY, 158, accuracy: 1.0 / 3)
        XCTAssertEqual(field.value as? String, "")
    }

    private func compare(_ actual: CGRect, _ expected: CGRect) {
        XCTAssertEqual(actual.minX, expected.minX, accuracy: 1.0 / 3)
        XCTAssertEqual(actual.minY, expected.minY, accuracy: 1.0 / 3)
        XCTAssertEqual(actual.width, expected.width, accuracy: 1.0 / 3)
        XCTAssertEqual(actual.height, expected.height, accuracy: 1.0 / 3)
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ state: String) {
        let hierarchy = XCTAttachment(string: app.debugDescription)
        hierarchy.name = "\(state)-accessibility"
        hierarchy.lifetime = .keepAlways
        add(hierarchy)
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "\(state)-screenshot"
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }
}
