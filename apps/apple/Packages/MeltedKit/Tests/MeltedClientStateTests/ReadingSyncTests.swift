// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
import MeltedCore
@testable import MeltedClientState

@MainActor private func workspace(_ stub: WorkspaceStub) async throws -> WorkspaceModel {
    let suite = "melted-i3-\(UUID())", defaults = try #require(UserDefaults(suiteName: suite))
    let model = WorkspaceModel(defaults: defaults, platform: .macOS, makeClient: { _ in stub })
    await model.discover(); model.acceptedServer = true; await model.login()
    defaults.removePersistentDomain(forName: suite)
    return model
}

@Test @MainActor func remoteStateRefreshesLoadedTailAndOpenArticleWithoutArrival() async throws {
    let stub = try WorkspaceStub()
    var values = (0..<5).map { n in var item = stub.item; item.id = "row-\(n)"; return item }
    await stub.serveItems(values); await stub.configure(pageSize: 2)
    let model = try await workspace(stub)
    await model.loadMore()
    model.selectedID = values[3].id; model.detail = values[3]
    values[3].state.saved = true; values[3].state.version += 1
    await stub.serveItems(values)
    await stub.serve(.init(changes: [.init(sequence: 1, entityId: values[3].id, kind: "state")], nextCursor: 1, hasMore: false))
    await model.pollSync()
    #expect(model.items.count == 4 && model.items[3].state.saved)
    #expect(model.detail?.state.saved == true && model.selectedID == values[3].id)
    #expect(model.arrivalSequences.isEmpty)
    await model.loadMore(); #expect(model.items.count == 5)
    await model.setActive(false)
}

@Test @MainActor func markingUnreadArticleReadKeepsReaderOpen() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    var item = stub.item; item.state.read = false
    model.items = [item]; model.total = 1; model.filter.view = "unread"
    model.selectedID = item.id; model.detail = item
    await model.updateState(for: item, read: true)
    #expect(model.items.isEmpty && model.total == 0)
    #expect(model.selectedID == item.id && model.detail?.state.read == true)
    await model.setActive(false)
}

@Test @MainActor func conflictReconcilesServerVersionWithoutOverwritingOtherDevice() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    let old = try #require(model.items.first)
    var remote = old; remote.state.read = true; remote.state.saved = false; remote.state.version += 2
    model.detail = old; model.selectedID = old.id
    await stub.serveItems([remote]); await stub.failState(.conflict)
    await model.updateState(for: old, saved: true)
    #expect(model.detail?.state == remote.state)
    #expect(model.items.first?.state == remote.state)
    #expect(model.banner?.contains("其他设备") == true && !model.mutating)
    await stub.failState(nil)
    await model.updateState(for: old, saved: true)
    #expect(model.detail?.state.read == true && model.detail?.state.saved == true)
    #expect(model.detail?.state.version == remote.state.version + 1)
    await model.setActive(false)
}

@Test @MainActor func failedMutationDoesNotPretendToSave() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    let old = try #require(model.items.first)
    await stub.failState(.cannotConnect)
    await model.updateState(for: old, saved: !old.state.saved)
    #expect(model.items.first?.state == old.state && model.banner != nil && !model.mutating)
    await model.setActive(false)
}

@Test @MainActor func lateMutationCannotRepopulateLoggedOutWorkspace() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    let old = try #require(model.items.first)
    await stub.configure(stateDelay: .milliseconds(100)); await stub.failState(.conflict)
    let task = Task { await model.updateState(for: old, saved: true) }
    while await stub.changedIDs.isEmpty { await Task.yield() }
    await model.logout(); await task.value
    #expect(!model.connected && !model.mutating && model.items.isEmpty && model.banner == nil)
}

@Test @MainActor func expiredPaginationRebuildsQueryWithoutEndingSession() async throws {
    let stub = try WorkspaceStub()
    let values = (0..<4).map { n in var value = stub.item; value.id = "row-\(n)"; return value }
    await stub.serveItems(values); await stub.configure(pageSize: 2)
    let model = try await workspace(stub)
    await stub.expirePage(); await model.loadMore()
    #expect(model.connected && !model.loading && model.items.count == 2)
    #expect(model.banner?.contains("列表已更新") == true)
    await model.loadMore(); #expect(model.items.count == 4)
    await model.setActive(false)
}

@Test @MainActor func expiredSyncCursorRebuildsAndRemovesMissingOpenContent() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    let old = try #require(model.items.first)
    model.selectedID = old.id; model.detail = old
    await stub.missing([old.id]); await stub.failSync(.cursorExpired)
    await model.pollSync()
    #expect(model.connected && model.items.isEmpty && model.detail == nil && model.selectedID == nil)
    await model.setActive(false)
}

@Test @MainActor func backgroundDuringProjectionDiscardsLateContentAndCursor() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    let old = try #require(model.items.first)
    var fresh = old; fresh.title = "新的正文"; fresh.revision += 1
    await stub.serveItems([fresh]); await stub.configure(listDelay: .milliseconds(100))
    await stub.serve(.init(changes: [.init(sequence: 1, entityId: fresh.id, kind: "upsert")], nextCursor: 1, hasMore: false))
    let calls = await stub.listCalls
    let sync = Task { await model.pollSync() }
    while await stub.listCalls == calls { await Task.yield() }
    await model.setActive(false); await sync.value
    #expect(model.items.first?.title == old.title)
    await stub.configure(); await model.setActive(true)
    #expect(model.items.first?.title == fresh.title)
    #expect(await stub.syncRequests == [0, 0])
    await model.setActive(false)
}

@Test @MainActor func contentRevisionRefreshesOpenDocumentAndRemoteFilterMembership() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    var remote = try #require(model.items.first)
    model.selectedID = remote.id; model.detail = remote
    remote.markdown = "远端更正的正文"; remote.revision += 1; remote.state.saved = false
    model.filter.view = "saved"
    await stub.serveItems([remote])
    await stub.serve(.init(changes: [.init(sequence: 1, entityId: remote.id, kind: "upsert")], nextCursor: 1, hasMore: false))
    await model.pollSync()
    #expect(model.items.isEmpty && model.total == 0)
    #expect(model.detail?.markdown == remote.markdown && model.selectedID == remote.id)
    await model.setActive(false)
}

@Test @MainActor func oldQueryCannotOverwriteNewFilter() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    await stub.configure(listDelay: .milliseconds(100))
    let calls = await stub.listCalls
    let old = Task { await model.reload() }
    while await stub.listCalls == calls { await Task.yield() }
    model.filter.q = "no-match-unique"
    await stub.configure(); await model.reload(); await old.value
    #expect(model.items.isEmpty && model.total == 0 && !model.loading)
    await model.setActive(false)
}

@Test @MainActor func delayedReloadCannotRestoreAnArticleAlreadyMarkedRead() async throws {
    let stub = try WorkspaceStub()
    var item = stub.item; item.state.read = false
    await stub.serveItems([item])
    let model = try await workspace(stub)
    model.filter.view = "unread"
    await stub.configure(listDelay: .milliseconds(100))
    let calls = await stub.listCalls
    let reload = Task { await model.reload() }
    while await stub.listCalls == calls { await Task.yield() }
    await model.updateState(for: item, read: true)
    await reload.value
    #expect(model.items.isEmpty && model.total == 0)
    await model.setActive(false)
}

@Test @MainActor func deletionInvalidatesAnInFlightDetailResponse() async throws {
    let stub = try WorkspaceStub(), model = try await workspace(stub)
    let item = try #require(model.items.first)
    await stub.configure(detailDelay: .milliseconds(100))
    model.selectedID = item.id
    let detail = Task { await model.select() }
    while !model.loadingDetail { await Task.yield() }
    await stub.serveItems([])
    await stub.serve(.init(changes: [.init(sequence: 1, entityId: item.id, kind: "delete")], nextCursor: 1, hasMore: false))
    await model.pollSync()
    await detail.value
    #expect(model.items.isEmpty && model.detail == nil && model.selectedID == nil && !model.loadingDetail)
    await model.setActive(false)
}

@Test @MainActor func oldSnapshotPaginationKeepsTheAdjustedUnreadCount() async throws {
    let stub = try WorkspaceStub()
    let values = (0..<4).map { n in
        var item = stub.item; item.id = "unread-\(n)"; item.state.read = false; return item
    }
    await stub.serveItems(values); await stub.configure(pageSize: 2)
    let model = try await workspace(stub)
    model.filter.view = "unread"; await model.reload()
    await model.updateState(for: values[0], read: true)
    #expect(model.total == 3)
    // The server's existing query snapshot still contains four unread states.
    await model.loadMore()
    #expect(model.items.count == 3 && model.total == 3 && model.nextCursor == nil)
    #expect(!model.items.contains { $0.id == values[0].id })
    await model.setActive(false)
}
