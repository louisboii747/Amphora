import XCTest

@MainActor
final class ShellUITests: XCTestCase {
    func testWineStableVersion() throws {
        guard let executable = ProcessInfo.processInfo.environment["AMPHORA_WINE_STABLE"] else {
            throw XCTSkip("Set TEST_RUNNER_AMPHORA_WINE_STABLE to the verified Wine 11.0 executable")
        }
        let app = XCUIApplication()
        app.launch()
        defer { app.terminate() }
        app.typeKey(",", modifierFlags: .command)
        choose(executable, in: app)
        guard app.staticTexts["runtime.checked"].waitForExistence(timeout: 8) else {
            let error = app.staticTexts["runtime.error"]
            return XCTFail(error.exists ? error.label : "Wine version check did not complete")
        }
        XCTAssertTrue(app.staticTexts["wine-11.0"].exists)
    }

    func testExternalARM64Probe() throws {
        guard let path = ProcessInfo.processInfo.environment["AMPHORA_FIXTURE_DIR"] else {
            throw XCTSkip("Run script/test_runtime.sh to stage the ARM64 fixture")
        }
        let directory = URL(filePath: path)
        let fixture = directory.appending(path: "wine fixture")
        let failure = directory.appending(path: "failure")
        let slow = directory.appending(path: "slow")

        let app = XCUIApplication()
        app.launch()
        defer { app.terminate() }
        app.typeKey(",", modifierFlags: .command)
        choose(fixture.path, in: app)
        XCTAssertTrue(app.staticTexts["runtime.checked"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["wine-0.0.0 (Amphora ARM64 fixture)"].exists)
        let screenshot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        screenshot.name = "External ARM64 fixture"
        screenshot.lifetime = .keepAlways
        add(screenshot)

        choose(failure.path, in: app)
        let message = app.staticTexts["runtime.error"]
        XCTAssertTrue(message.waitForExistence(timeout: 8))
        let description = [message.label, message.value as? String ?? ""].joined(separator: " ")
        for expected in ["exited with status 23", "fixture stdout", "fixture stderr"] {
            XCTAssertTrue(description.contains(expected), description)
        }

        choose(slow.path, in: app)
        app.buttons["runtime.cancel"].click()
        XCTAssertTrue(app.staticTexts["Version check cancelled"].waitForExistence(timeout: 4))
    }

    private func choose(_ executable: String, in app: XCUIApplication) {
        app.buttons["runtime.choose"].click()
        let panel = app.windows["open-panel"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        app.typeKey("g", modifierFlags: [.command, .shift])
        let path = app.textFields["PathTextField"]
        XCTAssertTrue(path.waitForExistence(timeout: 5))
        path.typeText(executable)
        app.typeKey(.return, modifierFlags: [])
        panel.buttons["Check Version"].click()
    }

    func testRuntimePickerAndRealProcessFailure() {
        let app = XCUIApplication()
        app.launch()
        app.typeKey(",", modifierFlags: .command)
        choose("/usr/bin/printf", in: app)
        let panel = app.windows["open-panel"]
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
