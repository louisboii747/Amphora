import XCTest

@MainActor
final class ShellUITests: XCTestCase {
    func testRuntimePickerAndRealProcessFailure() {
        let app = XCUIApplication()
        app.launch()
        app.typeKey(",", modifierFlags: .command)
        app.buttons["runtime.choose"].click()
        let panel = app.windows["open-panel"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        app.typeKey("g", modifierFlags: [.command, .shift])
        let path = app.textFields["PathTextField"]
        XCTAssertTrue(path.waitForExistence(timeout: 5))
        path.typeText("/usr/bin/printf")
        app.typeKey(.return, modifierFlags: [])
        panel.buttons["Check Version"].click()

        XCTAssertTrue(app.staticTexts["runtime.failed"].waitForExistence(timeout: 8))
        let message = app.staticTexts["runtime.error"]
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        let description = [message.label, message.value as? String ?? ""].joined(separator: " ")
        XCTAssertTrue(description.contains("exited with status 1"), description)
        XCTAssertTrue(app.buttons["runtime.checkAgain"].exists)
        let screenshot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        screenshot.name = "Runtime-real-process-failure"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        app.buttons["runtime.choose"].click()
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        panel.buttons["Cancel"].click()
        XCTAssertTrue(app.staticTexts["runtime.failed"].waitForExistence(timeout: 5))
        app.terminate()
    }

    func testAppearancePersistsAcrossLaunches() {
        let app = XCUIApplication()
        app.launch()
        app.typeKey(",", modifierFlags: .command)

        let options = ["System", "Light", "Dark"]
        XCTAssertTrue(app.radioButtons["System"].waitForExistence(timeout: 5))
        let original = options.first { (app.radioButtons[$0].value as? NSNumber)?.intValue == 1 } ?? "System"
        defer {
            app.activate()
            app.typeKey(",", modifierFlags: .command)
            app.radioButtons[original].click()
            app.terminate()
        }

        for appearance in ["Dark", "Light", "System"] {
            app.radioButtons[appearance].click()
            XCTAssertEqual((app.radioButtons[appearance].value as? NSNumber)?.intValue, 1)
            let settings = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
            settings.name = "Settings-\(appearance)"
            settings.lifetime = .keepAlways
            add(settings)

            app.typeKey("1", modifierFlags: .command)
            XCTAssertTrue(app.staticTexts["No games yet"].waitForExistence(timeout: 5))
            let library = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
            library.name = "Library-\(appearance)"
            library.lifetime = .keepAlways
            add(library)

            app.terminate()
            app.launch()
            app.typeKey(",", modifierFlags: .command)
            XCTAssertTrue(app.radioButtons[appearance].waitForExistence(timeout: 5))
            XCTAssertEqual((app.radioButtons[appearance].value as? NSNumber)?.intValue, 1)
        }
    }

    func testSidebarAndKeyboardNavigation() {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.staticTexts["No games yet"].waitForExistence(timeout: 5))

        app.staticTexts["sidebar.bottles"].click()
        XCTAssertTrue(app.staticTexts["No bottles yet"].waitForExistence(timeout: 5))

        app.staticTexts["sidebar.settings"].click()
        XCTAssertTrue(app.staticTexts["Appearance"].waitForExistence(timeout: 5))

        app.typeKey("1", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["No games yet"].waitForExistence(timeout: 5))

        app.typeKey("2", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["No bottles yet"].waitForExistence(timeout: 5))

        app.typeKey("3", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["Appearance"].waitForExistence(timeout: 5))

        app.typeKey("1", modifierFlags: .command)
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(app.staticTexts["Appearance"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.windows.count, 1)
        app.terminate()
    }

    func testMainWindowCanBeReopened() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))

        app.typeKey("w", modifierFlags: .command)
        XCTAssertTrue(app.windows.firstMatch.waitForNonExistence(timeout: 5))

        app.menuBars.menuBarItems["File"].click()
        app.menuItems["Show Amphora"].click()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 5))
        app.terminate()
    }

    func testDestinationSnapshots() {
        let app = XCUIApplication()
        app.launch()

        let destinations = [
            ("1", "Library", "No games yet"),
            ("2", "Bottles", "No bottles yet"),
            ("3", "Settings", "Appearance")
        ]
        for (key, destination, title) in destinations {
            app.typeKey(key, modifierFlags: .command)
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
            let attachment = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
            attachment.name = destination
            attachment.lifetime = .keepAlways
            add(attachment)
        }

        app.terminate()
    }
}
