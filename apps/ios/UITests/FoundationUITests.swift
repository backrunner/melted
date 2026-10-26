// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import XCTest

final class FoundationUITests: XCTestCase {
    @MainActor
    func testLaunchAndInvalidAddressAreRecoverable() {
        let app = XCUIApplication()
        app.launchArguments = ["-appearance", "light", "-accountID", "", "-serverID", "", "-serverAddress", ""]
        app.launch()
        let address = app.textFields["server-address"]
        XCTAssertTrue(address.waitForExistence(timeout: 10))
        address.tap(); address.typeText("http://\n")
        let error = app.staticTexts["服务器地址无法使用"]
        let appeared = error.waitForExistence(timeout: 5)
        if !appeared { print(app.debugDescription) }
        XCTAssertTrue(appeared)
        XCTAssertTrue(error.label.contains("服务器地址无法使用"))
        XCTAssertTrue(address.exists)
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "connection-invalid"; shot.lifetime = .keepAlways; add(shot)
    }

    @MainActor func testConnectionViewportInBothOrientationsAndThemes() {
        continueAfterFailure = false
        defer { XCUIDevice.shared.orientation = .portrait }
        for theme in ["light", "dark"] {
            XCUIDevice.shared.orientation = .portrait
            Thread.sleep(forTimeInterval: 1)
            let app = XCUIApplication()
            app.launchArguments = ["-appearance", theme, "-accountID", "", "-serverAddress", ""]
            app.launch()
            let address = app.textFields["server-address"]
            XCTAssertTrue(address.waitForExistence(timeout: 10))
            let top = XCTAttachment(screenshot: app.screenshot()); top.name = "connection-top-\(theme)"; top.lifetime = .keepAlways; add(top)
            address.tap(); address.typeText("https://")
            let focused = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); focused.name = "connection-input-\(theme)"; focused.lifetime = .keepAlways; add(focused)
            XCTAssertTrue(address.isHittable)
            XCUIDevice.shared.orientation = .landscapeLeft
            Thread.sleep(forTimeInterval: 1)
            // A real scroll waits for rotation/input quiescence and exposes the bottom action.
            // Capturing immediately after orientation changes records a transitional frame.
            let form = app.scrollViews["connection-form"]
            for _ in 0..<4 {
                let keyboardTop = app.keyboards.firstMatch.exists ? app.keyboards.firstMatch.frame.minY : app.frame.maxY
                let visible = form.frame.intersection(CGRect(x: 0, y: 0, width: app.frame.width, height: keyboardTop))
                // Start near the viewport's top, clear of the keyboard accessory strip.
                let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: visible.midX, dy: visible.minY + min(100, visible.height * 0.4)))
                let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: visible.midX, dy: visible.minY + 12))
                start.press(forDuration: 0.05, thenDragTo: end)
                if app.buttons["connect-server"].isHittable { break }
            }
            if !app.buttons["connect-server"].isHittable { print(app.debugDescription) }
            XCTAssertTrue(app.buttons["connect-server"].isHittable)
            let landscape = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); landscape.name = "connection-landscape-\(theme)"; landscape.lifetime = .keepAlways; add(landscape)
            XCTAssertTrue(address.isHittable)
            XCUIDevice.shared.orientation = .portrait
            app.terminate()
        }
    }

    @MainActor func testSharedRenderingGalleryLaunches() {
        let app = XCUIApplication()
        app.launchArguments = ["--component-gallery", "-appearance", "light"]
        app.launch()
        XCTAssertTrue(app.staticTexts["周末阅读与城市散步"].waitForExistence(timeout: 10))
        let shot = XCTAttachment(screenshot: app.screenshot()); shot.name = "shared-components"; shot.lifetime = .keepAlways; add(shot)
    }

    @MainActor func testDarkAndAccessibilityGalleryRemainReadableAndScrollable() {
        for (name, category) in [("dark", "UICTContentSizeCategoryL"), ("accessibility", "UICTContentSizeCategoryAccessibilityXXXL")] {
            let app = XCUIApplication()
            app.launchArguments = ["--component-gallery", "-appearance", "dark",
                                   "-UIPreferredContentSizeCategoryName", category]
            app.launch()
            XCTAssertTrue(app.staticTexts["周末阅读与城市散步"].waitForExistence(timeout: 10))
            let top = XCTAttachment(screenshot: app.screenshot()); top.name = "gallery-\(name)-top"; top.lifetime = .keepAlways; add(top)
            let ending = app.staticTexts["没有匹配的内容"]
            for _ in 0..<8 where !ending.isHittable { app.swipeUp() }
            XCTAssertTrue(ending.isHittable)
            let bottom = XCTAttachment(screenshot: app.screenshot()); bottom.name = "gallery-\(name)-bottom"; bottom.lifetime = .keepAlways; add(bottom)
            app.terminate()
        }
    }
}
