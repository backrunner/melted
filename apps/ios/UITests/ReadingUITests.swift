// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import XCTest

@MainActor final class ReadingUITests: XCTestCase {
    private struct Configuration: Decodable { let url, username, password: String }
    private var configuration: Configuration!
    private var token = ""

    override func setUpWithError() throws {
        continueAfterFailure = false
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let file = root.appendingPathComponent(".local/ios-acceptance.json")
        guard FileManager.default.fileExists(atPath: file.path) else { throw XCTSkip("Requires isolated iOS acceptance server and reading fixtures") }
        configuration = try JSONDecoder().decode(Configuration.self, from: Data(contentsOf: file))
        XCUIDevice.shared.orientation = .portrait
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 15) {
        for _ in 0..<maxSwipes {
            let keyboardTop = app.keyboards.firstMatch.exists ? app.keyboards.firstMatch.frame.minY - 60 : app.frame.maxY - 60
            if element.exists && element.isHittable && element.frame.maxY <= keyboardTop { return }
            let viewport = app.scrollViews["connection-form"]
            let top = viewport.exists ? viewport.frame.minY + 16 : app.frame.minY + 140
            let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: keyboardTop - 20))
            let end = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.midX, dy: top))
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(element.isHittable, element.identifier)
    }

    private func launch(theme: String = "light", extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-appearance", theme, "-serverAddress", configuration.url, "-accountID", "", "-readingScale", "1"] + extra
        app.launch()
        XCTAssertTrue(app.buttons["connect-server"].waitForExistence(timeout: 10))
        app.buttons["connect-server"].tap()
        XCTAssertTrue(app.buttons["change-server"].waitForExistence(timeout: 15))
        let trust = app.switches["trust-server"]
        reveal(trust, in: app); trust.tap()
        let username = app.textFields["username"], password = app.secureTextFields["login-secret"]
        reveal(username, in: app); username.tap(); username.typeText(configuration.username)
        reveal(password, in: app); password.tap(); password.typeText(configuration.password)
        reveal(app.buttons["login"], in: app); app.buttons["login"].tap()
        XCTAssertTrue(app.buttons["open-settings"].waitForExistence(timeout: 20))
        return app
    }

    private func search(_ value: String, in app: XCUIApplication) {
        app.buttons["open-search"].tap()
        let field = app.textFields["search-query"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        app.buttons["清除关键词"].tap()
        field.tap(); field.typeText(value)
        app.buttons["完成"].tap()
        XCTAssertTrue(app.buttons["open-search"].waitForExistence(timeout: 5))
    }

    private func shot(_ name: String, _ app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    private func request(_ path: String, method: String = "GET", body: [String: Any]? = nil) async throws -> [String: Any] {
        var request = URLRequest(url: URL(string: configuration.url + path)!)
        request.httpMethod = method
        if let body { request.httpBody = try JSONSerialization.data(withJSONObject: body) }
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !token.isEmpty { request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        let (data, response) = try await URLSession.shared.data(for: request)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
    private func peerLogin() async throws {
        let session = try await request("/v1/auth/password/sessions", method: "POST", body: [
            "username": configuration.username, "password": configuration.password,
        ])
        token = try XCTUnwrap(session["access_token"] as? String)
    }
    private func state(_ id: String) async throws -> [String: Any] {
        let detail = try await request("/v1/briefings/" + id)
        return try XCTUnwrap(detail["state"] as? [String: Any])
    }
    private func peerSave(_ id: String, saved: Bool) async throws {
        let current = try await state(id)
        _ = try await request("/v1/briefings/" + id + "/state", method: "PUT", body: [
            "read": current["read"]!, "saved": saved, "hidden": false,
            "expected_version": current["version"]!, "mutation_id": UUID().uuidString,
        ])
    }

    func testReaderActionsAndRealRemoteState() async throws {
        try await peerLogin()
        try await peerSave("ios_reading", saved: false)
        let app = launch()
        search("阅读验收", in: app)
        let article = app.buttons["article-ios_reading"]
        XCTAssertTrue(article.waitForExistence(timeout: 10)); article.tap()
        let save = app.buttons["reader-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        XCTAssertEqual(save.label, "收藏")
        shot("reader-light-code", app)
        save.tap()
        XCTAssertTrue(app.buttons.matching(identifier: "reader-save").matching(NSPredicate(format: "label == '取消收藏'")).firstMatch.waitForExistence(timeout: 10))
        let saved = try await state("ios_reading")
        XCTAssertEqual(saved["saved"] as? Bool, true)
        XCTAssertEqual(saved["read"] as? Bool, true)
        // A separate HTTP session changes this account while the native app is inactive.
        XCUIDevice.shared.press(.home)
        try await peerSave("ios_reading", saved: false)
        app.activate()
        XCTAssertTrue(app.buttons.matching(identifier: "reader-save").matching(NSPredicate(format: "label == '收藏'")).firstMatch.waitForExistence(timeout: 20))
        let copy = app.buttons["复制代码"]
        reveal(copy, in: app); copy.tap()
        XCTAssertTrue(app.buttons["代码已复制"].waitForExistence(timeout: 3))
        let image = app.buttons["加载图片"]
        reveal(image, in: app)
        shot("reader-media-consent", app)
        image.tap()
        XCTAssertTrue(app.buttons["收起图片"].waitForExistence(timeout: 20))
        shot("reader-image-loaded", app)
        let sources = app.buttons["reader-sources"]
        reveal(sources, in: app); sources.tap()
        let source = app.buttons["步行记录来源"]
        reveal(source, in: app); source.tap()
        XCTAssertTrue(app.buttons["打开链接"].waitForExistence(timeout: 5))
        shot("reader-source-confirmation", app)
        if app.buttons["取消"].exists { app.buttons["取消"].tap() }
        else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.65)).tap() }
        XCTAssertTrue(app.buttons["打开链接"].waitForNonExistence(timeout: 5))
        app.buttons["reader-more"].tap()
        XCTAssertTrue(app.buttons["row-read-ios_reading"].exists)
        app.buttons["row-copy-ios_reading"].tap()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(article.waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["open-search"].label, "阅读验收")
        app.buttons["row-more-ios_reading"].tap()
        XCTAssertTrue(app.buttons["row-save-ios_reading"].waitForExistence(timeout: 5))
        shot("row-actions-light", app)
    }

    func testPaginationAndReturnPosition() throws {
        let app = launch(theme: "dark")
        search("分页阅读", in: app)
        let more = app.buttons["load-more"]
        for _ in 0..<2 { reveal(more, in: app, maxSwipes: 30); more.tap() }
        let tail = app.buttons["article-ios_page_65"]
        reveal(tail, in: app, maxSwipes: 50)
        let before = tail.frame.minY
        shot("pagination-tail-dark", app)
        tail.tap()
        XCTAssertTrue(app.buttons["reader-save"].waitForExistence(timeout: 10))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(tail.waitForExistence(timeout: 10))
        XCTAssertTrue(tail.isHittable)
        XCTAssertEqual(tail.frame.minY, before, accuracy: 60)
        shot("pagination-return-dark", app)
        search("没有这个关键词-空结果", in: app)
        XCTAssertTrue(app.buttons["清除搜索与筛选"].waitForExistence(timeout: 10))
        app.buttons["清除搜索与筛选"].tap()
        XCTAssertTrue(app.buttons["article-ios_reading"].waitForExistence(timeout: 10))
    }

    func testLargestTextAndDoubleReadingScale() throws {
        let app = launch(theme: "dark")
        app.terminate()
        app.launchArguments = ["-appearance", "dark", "-readingScale", "2",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        XCTAssertTrue(app.buttons["open-search"].waitForExistence(timeout: 20))
        search("阅读验收", in: app)
        let article = app.buttons["article-ios_reading"]
        XCTAssertTrue(article.waitForExistence(timeout: 10)); article.tap()
        let save = app.buttons["reader-save"]
        XCTAssertTrue(save.waitForExistence(timeout: 10))
        shot("reader-accessibility-double-title", app)
        reveal(save, in: app)
        XCTAssertGreaterThanOrEqual(save.frame.height, 44)
        let copy = app.buttons["复制代码"]
        reveal(copy, in: app); copy.tap()
        XCTAssertTrue(app.buttons["代码已复制"].waitForExistence(timeout: 3))
        shot("reader-accessibility-double-code", app)
        let sources = app.buttons["reader-sources"]
        reveal(sources, in: app, maxSwipes: 60); sources.tap()
        let source = app.buttons["步行记录来源"]
        reveal(source, in: app)
        XCTAssertGreaterThanOrEqual(source.frame.height, 44)
        shot("reader-accessibility-double-evidence", app)
    }
}
