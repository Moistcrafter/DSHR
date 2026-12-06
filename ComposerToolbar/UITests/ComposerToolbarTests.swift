import XCTest

final class ComposerToolbarTests: XCTestCase {
    @MainActor
    func testTranscriptDragDismissesKeyboard() {
        let app = XCUIApplication()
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
    func testComposerFitsMultilineDraft() {
        continueAfterFailure = false
        let app = XCUIApplication()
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
