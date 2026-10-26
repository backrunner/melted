// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import XCTest

/// Opt-in real HTTP/Keychain acceptance against the isolated production-API harness.
/// Credentials are generated locally and never included in source or screenshots.
@MainActor final class SessionUITests: XCTestCase {
    private struct Configuration: Decodable { let url, username, password, apiKey: String }
    private func configuration() throws -> Configuration {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appendingPathComponent(".local/ios-acceptance.json")
        guard FileManager.default.fileExists(atPath: file.path) else { throw XCTSkip("Start the isolated iOS acceptance API and provide .local/ios-acceptance.json") }
        return try JSONDecoder().decode(Configuration.self, from: Data(contentsOf: file))
    }
    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<10 {
            let form = app.scrollViews["connection-form"]
            let viewport = form.exists ? form : app
            let top = max(viewport.frame.minY, app.frame.minY + 1)
            let keyboardTop = app.keyboards.firstMatch.exists ? app.keyboards.firstMatch.frame.minY : app.frame.maxY - 1
            let bottom = min(viewport.frame.maxY, keyboardTop)
            if element.isHittable && element.frame.minY >= top && element.frame.maxY <= bottom { break }
            let upper = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: viewport.frame.midX, dy: top + 12))
            // The keyboard query excludes its accessory strip; keep gestures above it.
            let gestureBottom = app.keyboards.firstMatch.exists ? min(bottom - 12, keyboardTop - 60) : bottom - 12
            let lower = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: viewport.frame.midX, dy: gestureBottom))
            if element.frame.minY < top { upper.press(forDuration: 0.05, thenDragTo: lower) }
            else { lower.press(forDuration: 0.05, thenDragTo: upper) }
        }
        XCTAssertTrue(element.isHittable)
    }
    private func shot(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot()); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func enterServer(_ app: XCUIApplication, url: String) {
        let address = app.textFields["server-address"]
        XCTAssertTrue(address.waitForExistence(timeout: 10))
        XCTAssertEqual(address.value as? String, url)
        app.buttons["connect-server"].tap()
        XCTAssertTrue(app.buttons["change-server"].waitForExistence(timeout: 15))
        let trust = app.switches["trust-server"]
        reveal(trust, in: app); trust.tap()
    }
    private func logout(_ app: XCUIApplication) {
        app.buttons["open-settings"].tap()
        shot("settings", app)
        let button = app.buttons["logout"]; reveal(button, in: app)
        button.tap()
        XCTAssertTrue(app.textFields["server-address"].waitForExistence(timeout: 15))
    }
    func testRealPasswordAPIKeyAndKeySessionLifecycle() throws {
        continueAfterFailure = false
        let config = try configuration(), app = XCUIApplication()
        app.launchArguments = ["-appearance", "light", "-serverAddress", config.url, "-accountID", "", "-serverID", ""]
        app.launch()
        // The explicit empty restore identity cannot match discovery; return to address entry.
        if app.buttons["change-server"].waitForExistence(timeout: 3) { app.buttons["change-server"].tap() }
        shot("connection-light", app)
        enterServer(app, url: config.url)
        shot("server-confirmation-light", app)
        let username = app.textFields["username"], secret = app.secureTextFields["login-secret"]
        reveal(username, in: app); username.tap(); username.typeText(config.username)
        reveal(secret, in: app); secret.tap(); secret.typeText("deliberately-invalid")
        shot("password-input-light", app)
        reveal(app.buttons["login"], in: app); app.buttons["login"].tap()
        XCTAssertTrue(app.staticTexts["账号、密码或 API Key 不正确"].waitForExistence(timeout: 15))
        reveal(secret, in: app); secret.tap(); secret.typeText(config.password)
        reveal(app.buttons["login"], in: app); app.buttons["login"].tap()
        XCTAssertTrue(app.buttons["open-settings"].waitForExistence(timeout: 20))
        shot("password-library-light", app)
        let article = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'article-'")).firstMatch
        XCTAssertTrue(article.waitForExistence(timeout: 15)); article.tap()
        XCTAssertTrue(app.scrollViews.firstMatch.waitForExistence(timeout: 10))
        shot("reader-light", app)
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["open-search"].tap()
        let query = app.textFields["search-query"]; XCTAssertTrue(query.waitForExistence(timeout: 5))
        query.tap(); query.typeText("阅读")
        shot("search-input-light", app)
        app.buttons["完成"].tap()
        shot("search-results-light", app)
        // Terminate and relaunch without command-line defaults: exercise actual saved Keychain session.
        app.terminate(); app.launchArguments = ["-appearance", "dark"]; app.launch()
        XCTAssertTrue(app.buttons["open-settings"].waitForExistence(timeout: 20))
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(app.buttons["open-settings"].waitForExistence(timeout: 10))
        shot("restored-library-dark", app)
        logout(app)
        enterServer(app, url: config.url)
        let method = app.buttons["auth-method"]
        reveal(method, in: app); method.tap(); app.buttons["API Key"].tap()
        reveal(secret, in: app); secret.tap(); secret.typeText(config.apiKey)
        reveal(app.buttons["login"], in: app); app.buttons["login"].tap()
        XCTAssertTrue(app.buttons["open-settings"].waitForExistence(timeout: 20))
        logout(app)
        enterServer(app, url: config.url)
        reveal(method, in: app); method.tap(); app.buttons["身份密钥"].tap()
        reveal(app.buttons["login"], in: app); app.buttons["login"].tap()
        if app.buttons["login-local"].waitForExistence(timeout: 5) {
            reveal(app.buttons["login-local"], in: app); app.buttons["login-local"].tap()
        }
        XCTAssertTrue(app.buttons["open-settings"].waitForExistence(timeout: 20))
        shot("key-library-dark", app)
        logout(app)
    }

    func testConnectionAtLargestAccessibilitySize() throws {
        continueAfterFailure = false
        let config = try configuration(), app = XCUIApplication()
        app.launchArguments = ["-appearance", "dark", "-serverAddress", config.url, "-accountID", "",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        enterServer(app, url: config.url)
        let username = app.textFields["username"], secret = app.secureTextFields["login-secret"]
        reveal(username, in: app); username.tap(); username.typeText(config.username)
        reveal(secret, in: app); secret.tap(); secret.typeText("temporary-input")
        shot("connection-accessibility-input", app)
        // Backgrounding clears secret input without losing the negotiated server or username.
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(app.buttons["change-server"].waitForExistence(timeout: 10))
        reveal(secret, in: app)
        XCTAssertEqual(secret.value as? String, "密码")
        reveal(app.buttons["login"], in: app)
        XCTAssertFalse(app.buttons["login"].isEnabled)
        shot("connection-accessibility", app)
    }
}
