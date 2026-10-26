// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
import MeltedCore
@testable import MeltedClientState

@Test @MainActor func searchFailureCannotPresentPreviousCountAsCurrentResults() async throws {
    let suite = "melted-search-\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let stub = try WorkspaceStub()
    let model = WorkspaceModel(defaults: defaults, platform: .macOS, makeClient: { _ in stub })
    await model.discover(); model.acceptedServer = true; await model.login()
    #expect(model.hasCurrentResults && model.total == 1)

    model.filter.q = "不存在的内容"
    // Even before the reload task starts, the old query cannot supply the count.
    #expect(!model.hasCurrentResults)
    await stub.failListing(.cannotConnect)
    await model.reload()
    #expect(model.currentResultError != nil)
    #expect(!model.hasCurrentResults)
    #expect(model.items.count == 1) // Keep the reading surface's last loaded data.
    model.dismissBanner()
    #expect(model.currentResultError != nil) // An unrelated banner dismissal cannot claim success.

    await stub.failListing(nil)
    await model.reload()
    #expect(model.hasCurrentResults)
    #expect(model.currentResultError == nil)
    #expect(model.total == 0 && model.items.isEmpty)
    await model.logout()
    #expect(model.resultStatus == .idle && !model.hasCurrentResults)
}

@Test @MainActor func searchPaginationKeepsTotalDistinctFromLoadedCountAndRejectsOldCursor() async throws {
    let suite = "melted-search-\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let stub = try WorkspaceStub()
    let rows = (1...3).map { index in
        var item = stub.item; item.id = "search-\(index)"; return item
    }
    await stub.serveItems(rows); await stub.configure(pageSize: 1)
    let model = WorkspaceModel(defaults: defaults, platform: .macOS, makeClient: { _ in stub })
    await model.discover(); model.acceptedServer = true; await model.login()
    #expect(model.total == 3 && model.items.count == 1)
    await stub.failListing(.cannotConnect)
    await model.loadMore()
    #expect(model.hasCurrentResults && model.paginationError != nil)
    #expect(model.total == 3 && model.items.count == 1)
    await stub.failListing(nil)
    await model.loadMore()
    #expect(model.paginationError == nil && model.items.count == 2 && model.total == 3)

    let calls = await stub.listCalls
    model.filter.q = "另一个查询"
    await model.loadMore()
    #expect(await stub.listCalls == calls)
    #expect(!model.hasCurrentResults)
}

@Test @MainActor func lateSearchResponseCannotRestoreOldCountOrResultAvailability() async throws {
    let suite = "melted-search-\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let stub = try WorkspaceStub()
    let model = WorkspaceModel(defaults: defaults, platform: .macOS, makeClient: { _ in stub })
    await model.discover(); model.acceptedServer = true; await model.login()
    let initialCalls = await stub.listCalls
    await stub.configure(listDelay: .milliseconds(500))
    let previous = Task { await model.reload() }
    while await stub.listCalls == initialCalls { await Task.yield() }
    #expect(!model.hasCurrentResults)
    model.filter.q = "新的空查询"
    await stub.configure()
    await model.reload()
    #expect(model.hasCurrentResults && model.total == 0)
    await previous.value
    #expect(model.hasCurrentResults && model.total == 0 && model.items.isEmpty)
}
