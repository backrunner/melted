// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Combine
import MeltedCore

@MainActor
public final class WorkspaceModel: ObservableObject {
    @Published public var serverAddress: String
    @Published public var localCredentialOption = false
    @Published public var identityStorage: String
    @Published public private(set) var authenticationMethod: AuthenticationMethod?
    private let browserAuthentication: (any BrowserAuthenticating)?
    public let platform: WorkspacePlatform
    @Published public var discovery: Discovery?
    @Published public var manifest: ProcessingManifest?
    @Published public var acceptedServer = false
    @Published public var connected = false
    @Published public var connecting = false
    @Published public var loading = false
    @Published public var loadingDetail = false
    @Published public var mutating = false
    /// Classified failure for the connection flow; surface errors replace the whole screen,
    /// inline ones sit next to the control that failed.
    @Published public var failure: WorkspaceFailure?
    /// Failures that happen while already reading keep the loaded content and only raise a banner.
    @Published public var banner: String?
    /// Server change sequences retrigger feedback even when an existing row is updated.
    @Published public private(set) var arrivalSequences: [String: Int] = [:]
    @Published public var filter = FilterSelection()
    @Published public var terms: [Term] = []
    @Published public var items: [Briefing] = []
    @Published public var selectedID: String?
    @Published public var detail: Briefing?
    @Published public var nextCursor: String?
    @Published public var total = 0
    @Published public private(set) var resultStatus: WorkspaceResultStatus = .idle
    @Published public private(set) var paginationError: String?
    public var hasCurrentResults: Bool { resultStatus == .ready(filter) }
    public var currentResultError: String? {
        guard case let .failed(selection, message) = resultStatus, selection == filter else { return nil }
        return message
    }
    @Published public var searchRequest = 0
    private var client: (any WorkspaceClient)?
    public var pluginClient: (any PluginClient)? { connected ? client : nil }
    public var serverSettingsClient: (any ServerSettingsClient)? { connected ? client as? any ServerSettingsClient : nil }
    private let defaults: UserDefaults
    private let makeClient: (URL) -> any WorkspaceClient
    private var queryGeneration = UUID()
    private var detailGeneration = UUID()
    private var connectionGeneration = UUID()
    private var hasBootstrapped = false
    private var syncTask: Task<Void, Never>?
    private var syncCursor: Int?
    private var arrivalTask: Task<Void, Never>?
    private var syncGeneration = UUID()
    private var syncing = false
    private var contentEpoch = UUID()
    private var stateOverrides: [String: ReadingState] = [:]
    private var snapshotExcludedIDs = Set<String>()

    public init(defaults: UserDefaults = .standard, platform: WorkspacePlatform = .current,
                browserAuthentication: (any BrowserAuthenticating)? = nil,
                makeClient: @escaping (URL) -> any WorkspaceClient = { APIClient(url: $0) }) {
        self.defaults = defaults
        self.platform = platform
        self.browserAuthentication = browserAuthentication
        self.makeClient = makeClient
        serverAddress = defaults.string(forKey: "serverAddress") ?? platform.initialServerAddress
        identityStorage = defaults.string(forKey: "identityStorage") ?? "session"
    }

    /// Invalidates an in-flight connection before a cancelled request can publish its result.
    public func cancelConnection() {
        connectionGeneration = UUID()
        browserAuthentication?.cancel()
        connecting = false; failure = nil
    }

    public func resetConnection() {
        guard !connecting else { return }
        connectionGeneration = UUID()
        client = nil; discovery = nil; manifest = nil
        acceptedServer = false; localCredentialOption = false; failure = nil; banner = nil
        authenticationMethod = nil
    }

    public func discover() async {
        guard !connecting else { return }
        let generation = UUID(); connectionGeneration = generation
        connecting = true; failure = nil; discovery = nil; manifest = nil; acceptedServer = false
        client = nil; authenticationMethod = nil; localCredentialOption = false
        defer { if connectionGeneration == generation { connecting = false } }
        do {
            let url = try APIClient.validatedURL(serverAddress)
            let candidate = makeClient(url)
            let (d, m) = try await candidate.discover()
            guard generation == connectionGeneration else { return }
            client = candidate; discovery = d; manifest = m
            authenticationMethod = d.auth.preferredMethod
        } catch {
            guard generation == connectionGeneration else { return }
            failure = classify(error, source: .discovery)
        }
    }
    public func bootstrap() async {
        // A reopened window must not start another Keychain restore or replace the active client.
        guard !hasBootstrapped else { return }
        hasBootstrapped = true
        guard let account = defaults.string(forKey: "accountID"), !account.isEmpty else { return }
        await discover()
        guard let client, let discovery, let account = defaults.string(forKey: "accountID"),
              defaults.string(forKey: "serverID") == discovery.serverId,
              defaults.string(forKey: "manifestVersion") == discovery.processingManifestVersion else { return }
        let generation = connectionGeneration
        connecting = true
        defer { if generation == connectionGeneration { connecting = false } }
        do {
            if try await client.restore(account: account) {
                guard generation == connectionGeneration, !Task.isCancelled else { return }
                acceptedServer = true; connected = true; await loadInitial(); startSync()
            }
        } catch {
            guard generation == connectionGeneration else { return }
            let failure = classify(error, source: .restore)
            // A rejected session is dropped; a transient failure (keychain, network) keeps the
            // stored account so retrying does not make the user redo the whole connection flow.
            if failure.kind == .sessionExpired { defaults.removeObject(forKey: "accountID") }
            self.failure = failure
        }
    }
    public func selectAuthenticationMethod(_ method: AuthenticationMethod) {
        guard !connecting, discovery?.auth.supportedMethods.contains(method) == true, authenticationMethod != method else { return }
        authenticationMethod = method; failure = nil; localCredentialOption = false
    }
    public func login(localOnly: Bool = false, credential: LoginCredential? = nil) async {
        guard !connecting, acceptedServer, let client, let discovery, let method = authenticationMethod,
              discovery.auth.supportedMethods.contains(method) == true else { return }
        if method == .password || method == .apiKey {
            guard credential?.method == method else { return }
        }
        let generation = connectionGeneration
        connecting = true; failure = nil; localCredentialOption = false
        defer { if generation == connectionGeneration { connecting = false } }
        do {
            let account: String
            let storage: String
            if method == .browser {
                guard let browserAuthentication else { throw APIError.incompatible }
                let state = IdentityProof.random(), verifier = IdentityProof.random()
                let url = try await client.browserStart(state: state, verifier: verifier)
                try Task.checkCancellation()
                guard generation == connectionGeneration else { return }
                let callback = try await browserAuthentication.authenticate(url)
                try Task.checkCancellation()
                guard generation == connectionGeneration else { return }
                account = try await client.browserExchange(callback: callback, state: state, verifier: verifier)
                storage = "browser"
            } else if method == .key {
                let localPreference = "localIdentity|\(serverAddress)|\(discovery.serverId)"
                let useLocal = localOnly || defaults.bool(forKey: localPreference)
                account = try await client.login(localOnly: useLocal)
                guard generation == connectionGeneration, !Task.isCancelled else { return }
                defaults.set(useLocal, forKey: localPreference)
                storage = useLocal ? "local" : "keychain"
            } else if let credential {
                account = try await client.credentialLogin(credential)
                storage = method.rawValue
            } else {
                return
            }
            try Task.checkCancellation()
            guard generation == connectionGeneration else { return }
            identityStorage = storage
            defaults.set(identityStorage, forKey: "identityStorage")
            defaults.set(serverAddress, forKey: "serverAddress")
            defaults.set(discovery.serverId, forKey: "serverID")
            defaults.set(discovery.processingManifestVersion, forKey: "manifestVersion")
            defaults.set(account, forKey: "accountID")
            connected = true; await loadInitial(); startSync()
        } catch is CancellationError {} catch {
            guard generation == connectionGeneration else { return }
            failure = classify(error, source: .login(method))
        }
    }
    public func loadInitial() async {
        guard connected, let client else { return }
        let generation = connectionGeneration
        // Establish the boundary before loading content, not twelve seconds later:
        // deliveries between the first page and the first poll must not be skipped.
        let anchor = (try? await client.syncAnchor()) ?? 0
        guard connected, generation == connectionGeneration else { return }
        syncCursor = anchor
        do {
            let result = try await client.taxonomy()
            guard connected, generation == connectionGeneration else { return }
            terms = result
        } catch { if generation == connectionGeneration { report(error) } }
        guard connected, generation == connectionGeneration else { return }
        await reload()
    }
    public func reload() async {
        guard connected, let client else { return }
        let generation = UUID(); queryGeneration = generation; let selection = filter
        loading = true; failure = nil
        resultStatus = .loading(selection); paginationError = nil
        defer { if queryGeneration == generation { loading = false } }
        do {
            try await Task.sleep(for: .milliseconds(180))
            let page = try await client.list(selection, cursor: nil)
            try Task.checkCancellation()
            guard generation == queryGeneration, selection == filter else { return }
            let projected = page.items.map(applyingKnownState).filter { matchesView($0.state) }
            snapshotExcludedIDs = Set(page.items.map(\.id)).subtracting(projected.map(\.id))
            items = projected; nextCursor = page.nextCursor
            total = max(0, page.total - snapshotExcludedIDs.count)
            resultStatus = .ready(selection)
            banner = nil
        } catch is CancellationError {} catch {
            if generation == queryGeneration, selection == filter {
                resultStatus = .failed(selection, classify(error, source: .refresh).message)
                report(error)
            }
        }
    }
    public func loadMore() async {
        guard connected, hasCurrentResults, let client, let cursor = nextCursor, !loading else { return }
        let generation = queryGeneration, epoch = contentEpoch, selection = filter
        loading = true; paginationError = nil
        defer { if generation == queryGeneration { loading = false } }
        do {
            let page = try await client.list(selection, cursor: cursor)
            try Task.checkCancellation()
            guard connected, generation == queryGeneration, selection == filter, epoch == contentEpoch else { return }
            let ids = Set(items.map(\.id))
            let projected = page.items.map(applyingKnownState)
            snapshotExcludedIDs.formUnion(projected.filter { !matchesView($0.state) }.map(\.id))
            items += projected.filter { !ids.contains($0.id) && matchesView($0.state) }
            nextCursor = page.nextCursor; total = max(0, page.total - snapshotExcludedIDs.count); banner = nil
        } catch is CancellationError {} catch APIError.response(410, "cursor_expired") {
            guard generation == queryGeneration else { return }
            loading = false
            await reload()
            if connected, selection == filter, banner == nil { banner = "列表已更新，请继续载入" }
        } catch {
            if generation == queryGeneration, selection == filter, connected {
                paginationError = classify(error, source: .refresh).message
                report(error)
            }
        }
    }

    public func closeDetail() {
        detailGeneration = UUID(); selectedID = nil; detail = nil; loadingDetail = false
    }

    public func select() async {
        let generation = UUID(); detailGeneration = generation
        guard let client, let id = selectedID else { detail = nil; loadingDetail = false; return }
        detail = nil; loadingDetail = true
        defer { if generation == detailGeneration { loadingDetail = false } }
        do {
            let d = try await client.detail(id); try Task.checkCancellation()
            guard generation == detailGeneration, selectedID == id else { return }
            detail = applyingKnownState(d)
            loadingDetail = false
            if detail?.state.read == false {
                try await Task.sleep(for: .milliseconds(300))
                try Task.checkCancellation()
                guard generation == detailGeneration, selectedID == id, detail?.id == id else { return }
                await updateState(for: d, read: true)
            }
        } catch is CancellationError {} catch {
            if generation == detailGeneration {
                if isMissing(error) { removeContent(id) }
                report(error)
            }
        }
    }
    public func updateState(saved: Bool? = nil, read: Bool? = nil) async {
        guard let detail else { return }
        await updateState(for: detail, saved: saved, read: read)
    }
    public func updateState(for item: Briefing, saved: Bool? = nil, read: Bool? = nil) async {
        guard let client, !mutating else { return }
        // Prefer the newest known version, regardless of which row was invoked.
        var current = items.first(where: { $0.id == item.id }) ?? item
        if let detail, detail.id == item.id, detail.state.version > current.state.version { current.state = detail.state }
        current = applyingKnownState(current)
        let generation = connectionGeneration
        contentEpoch = UUID(); mutating = true
        defer { if generation == connectionGeneration { mutating = false } }
        var state = current.state
        if let saved { state.saved = saved }; if let read { state.read = read }
        do {
            let result = try await client.setState(current.id, state: state, mutationID: UUID().uuidString)
            try Task.checkCancellation()
            guard generation == connectionGeneration else { return }
            applyState(result, id: current.id); banner = nil
        } catch is CancellationError {} catch APIError.response(409, _) {
            guard generation == connectionGeneration else { return }
            do {
                let latest = try await client.detail(current.id)
                guard generation == connectionGeneration else { return }
                applyState(latest.state, id: current.id)
                banner = "这条内容已在其他设备更新，已载入最新状态，请重试"
            } catch {
                guard generation == connectionGeneration else { return }
                if isMissing(error) { removeContent(current.id) }
                report(error)
            }
        } catch {
            guard generation == connectionGeneration else { return }
            if isMissing(error) { removeContent(current.id) }
            report(error)
        }
    }

    private func applyingKnownState(_ item: Briefing) -> Briefing {
        var value = item
        if let known = stateOverrides[item.id], known.version > item.state.version { value.state = known }
        return value
    }
    private func matchesView(_ state: ReadingState) -> Bool {
        !state.hidden && (filter.view != "unread" || !state.read) && (filter.view != "saved" || state.saved)
    }
    private func applyState(_ state: ReadingState, id: String) {
        guard (stateOverrides[id]?.version ?? 0) <= state.version else { return }
        stateOverrides[id] = state
        if matchesView(state), snapshotExcludedIDs.remove(id) != nil { total += 1 }
        if detail?.id == id, (detail?.state.version ?? 0) <= state.version { detail?.state = state }
        if let index = items.firstIndex(where: { $0.id == id }), items[index].state.version <= state.version {
            items[index].state = state
            if !matchesView(state) {
                items.remove(at: index); snapshotExcludedIDs.insert(id); total = max(0, total - 1)
            }
        }
        // Marking an unread article read must not dismiss the article being read.
        if state.hidden { removeContent(id) }
    }
    private func removeContent(_ id: String) {
        if items.contains(where: { $0.id == id }) { items.removeAll { $0.id == id }; total = max(0, total - 1) }
        arrivalSequences.removeValue(forKey: id); stateOverrides.removeValue(forKey: id)
        if selectedID == id { closeDetail() }
    }
    private func isMissing(_ error: Error) -> Bool {
        if case APIError.response(404, _) = error { return true }
        return false
    }

    public func logout() async {
        guard let client else { return }
        do {
            try await client.logout()
            browserAuthentication?.cancel()
            queryGeneration = UUID(); detailGeneration = UUID(); connectionGeneration = UUID()
            connected = false; items = []; terms = []; detail = nil; selectedID = nil; filter = .init()
            discovery = nil; manifest = nil; acceptedServer = false; failure = nil; banner = nil
            authenticationMethod = nil; localCredentialOption = false
            arrivalSequences = [:]; syncCursor = nil; nextCursor = nil; total = 0
            resultStatus = .idle; paginationError = nil
            loading = false; loadingDetail = false; mutating = false
            stateOverrides = [:]; snapshotExcludedIDs = []; contentEpoch = UUID()
            defaults.removeObject(forKey: "accountID")
            stopSync()
        } catch { report(error) }
    }
    public func dismissBanner() { banner = nil }

    public var filterSummary: String {
        let labels = [filter.q.trimmingCharacters(in: .whitespacesAndNewlines)]
            + (filter.categoryIds + filter.tagIds + filter.subjectIds).map { id in
                let name = termName(id); return name.isEmpty ? id : name
            }
        let selected = labels.filter { !$0.isEmpty }
        return selected.isEmpty ? "搜索" : selected.joined(separator: "、")
    }
    public func clearSearch() {
        filter.q = ""; filter.categoryIds = []; filter.tagIds = []; filter.subjectIds = []
    }

    public func termName(_ id: String?) -> String { terms.first { $0.id == id }?.name ?? "" }
    public func toggle(_ id: String, kind: String) {
        switch kind {
        case "category": toggleID(id, in: &filter.categoryIds)
        case "tag": toggleID(id, in: &filter.tagIds)
        case "subject": toggleID(id, in: &filter.subjectIds)
        default: break
        }
    }
    private func toggleID(_ id: String, in values: inout [String]) { if values.contains(id) { values.removeAll { $0 == id } } else { values.append(id) } }
    public func selectedTerms(_ kind: String) -> [String] { switch kind { case "category": filter.categoryIds; case "tag": filter.tagIds; default: filter.subjectIds } }
    // MARK: - Failure classification

    private func classify(_ error: Error, source: FailureSource) -> WorkspaceFailure {
        if let error = error as? APIError, case .syncCredentialsUnavailable = error { localCredentialOption = true }
        switch error {
        case APIError.invalidServer:
            return .init(kind: .invalidAddress, technical: nil, source: source)
        case APIError.incompatible:
            return .init(kind: .incompatible, technical: nil, source: source)
        case APIError.localCredentials:
            return .init(kind: .lessThan, technical: nil, source: source)
        case APIError.syncCredentialsUnavailable:
            return .init(kind: .lessThan, technical: nil, source: source)
        case APIError.oversizedResponse:
            return .init(kind: .unexpected, technical: "oversized_response", source: source)
        case let APIError.response(status, code):
            return .init(kind: classify(status: status, code: code), technical: "\(status) \(code)", source: source)
        default:
            break
        }
        if error is DecodingError {
            return .init(kind: .unexpected, technical: "decoding_failed", source: source)
        }
        let urlError = (error as? URLError) ?? (error as NSError).underlyingURLError
        switch urlError?.code {
        case .some(.notConnectedToInternet), .some(.networkConnectionLost), .some(.dataNotAllowed):
            return .init(kind: .offline, technical: urlError.map { "\($0.code.rawValue)" }, source: source)
        case .some(.cannotFindHost), .some(.dnsLookupFailed):
            return .init(kind: .hostNotFound, technical: urlError.map { "\($0.code.rawValue)" }, source: source)
        case .some(.cannotConnectToHost), .some(.networkConnectionLost), .some(.timedOut), .some(.secureConnectionFailed),
             .some(.serverCertificateHasBadDate), .some(.serverCertificateUntrusted), .some(.serverCertificateNotYetValid),
             .some(.serverCertificateHasUnknownRoot), .some(.clientCertificateRejected), .some(.clientCertificateRequired):
            return .init(kind: .cannotReach, technical: urlError.map { "\($0.code.rawValue)" }, source: source)
        default:
            return .init(kind: .unexpected, technical: urlError.map { "\($0.code.rawValue)" }, source: source)
        }
    }

    private func classify(status: Int, code: String) -> WorkspaceFailure.Kind {
        switch (status, code) {
        case (_, "invalid_credentials"): .invalidCredentials
        case (_, "auth_method_unavailable"): .authMethodUnavailable
        case (_, "registration_closed"): .registrationClosed
        case (401, _), (403, _): .sessionExpired
        case (410, _): .incompatible
        case (429, _): .busy
        default: .unexpected
        }
    }

    /// Failure while the user already has content: keep what is on screen, say so in a banner.
    private func report(_ error: Error) {
        if let error = error as? APIError, case .syncCredentialsUnavailable = error { localCredentialOption = true }
        if let error = error as? APIError, case let .response(status, _) = error, status == 401 || status == 403 {
            endSession()
            failure = classify(error, source: .refresh)
            return
        }
        banner = classify(error, source: .refresh).message
    }

    /// Drops credentials and returns to the connection flow without discarding the failure shown.
    private func endSession() {
        browserAuthentication?.cancel()
        queryGeneration = UUID(); detailGeneration = UUID(); connectionGeneration = UUID()
        stopSync()
        connected = false; items = []; terms = []; detail = nil; selectedID = nil
        acceptedServer = false; localCredentialOption = false
        // Losing a session does not make the server's negotiated login methods unsupported.
        // Keep a valid selection so the connection form can actually offer sign-in again.
        if let method = authenticationMethod, discovery?.auth.supportedMethods.contains(method) == true {
            authenticationMethod = method
        } else {
            authenticationMethod = discovery?.auth.preferredMethod
        }
        arrivalSequences = [:]; syncCursor = nil; nextCursor = nil; total = 0; filter = .init()
        resultStatus = .idle; paginationError = nil
        loading = false; loadingDetail = false; mutating = false
        stateOverrides = [:]; snapshotExcludedIDs = []; contentEpoch = UUID()
        defaults.removeObject(forKey: "accountID")
    }

    // MARK: - Sync and arrival

    private func startSync() {
        stopSync()
        guard active, connected else { return }
        arrivalTask?.cancel()
        let task = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(12))
                guard let self, !Task.isCancelled, self.connected, self.client != nil else { return }
                await self.pollSync()
            }
        }
        syncTask = task
    }

    /// Commit the cursor and visible projection together only after all reads succeed.
    public func pollSync() async {
        guard connected, active, !syncing, !loading, !mutating, let client else { return }
        let generation = syncGeneration
        syncing = true
        defer { if generation == syncGeneration { syncing = false } }
        do {
            var cursor = syncCursor ?? 0
            var arrivals: [String: Int] = [:]
            var changed = Set<String>(), deleted = Set<String>()
            for _ in 0..<20 {
                let page = try await client.syncChanges(after: cursor)
                try Task.checkCancellation()
                guard generation == syncGeneration, connected else { return }
                for change in page.changes {
                    guard ["upsert", "state", "delete"].contains(change.kind) else { throw APIError.incompatible }
                    changed.insert(change.entityId)
                    if change.kind == "delete" {
                        deleted.insert(change.entityId); arrivals.removeValue(forKey: change.entityId)
                    } else {
                        deleted.remove(change.entityId)
                        if change.kind == "upsert" { arrivals[change.entityId] = change.sequence }
                    }
                }
                guard page.nextCursor >= cursor, !page.hasMore || page.nextCursor > cursor else { throw APIError.incompatible }
                cursor = page.nextCursor
                if !page.hasMore { break }
            }
            if !changed.isEmpty {
                guard try await refreshProjection(changed: changed, deleted: deleted, arrivals: arrivals, sync: generation) else { return }
            }
            guard generation == syncGeneration, connected else { return }
            syncCursor = cursor
        } catch is CancellationError {} catch APIError.response(410, "cursor_expired") {
            guard generation == syncGeneration, connected else { return }
            do {
                let anchor = try await client.syncAnchor()
                guard generation == syncGeneration else { return }
                let loaded = Set(items.map(\.id) + [selectedID].compactMap { $0 })
                if try await refreshProjection(changed: loaded, deleted: [], arrivals: [:], sync: generation) {
                    syncCursor = anchor
                }
            } catch { if generation == syncGeneration, connected { report(error) } }
        } catch {
            if generation == syncGeneration, connected { report(error) }
        }
    }

    /// Rebase the loaded window onto a fresh query snapshot. Old cursors contain old
    /// state, so merging only the first page would leave the loaded tail inconsistent.
    private func refreshProjection(changed: Set<String>, deleted: Set<String>, arrivals: [String: Int], sync: UUID) async throws -> Bool {
        guard connected, !loading, !mutating, let client else { return false }
        let query = queryGeneration, epoch = contentEpoch, selection = filter
        let opened = selectedID, detailToken = detailGeneration
        let targetCount = min(2000, max(1, items.count + arrivals.keys.filter { id in !items.contains { $0.id == id } }.count))
        var page = try await client.list(selection, cursor: nil)
        var refreshed = page.items
        var seen = Set(refreshed.map(\.id)), cursors = Set<String>()
        while refreshed.count < targetCount, let cursor = page.nextCursor {
            guard active, sync == syncGeneration, query == queryGeneration, epoch == contentEpoch else { return false }
            guard cursors.count < 100, cursors.insert(cursor).inserted else { throw APIError.incompatible }
            let next = try await client.list(selection, cursor: cursor)
            guard next.queryHash == page.queryHash else { throw APIError.incompatible }
            refreshed += next.items.filter { seen.insert($0.id).inserted }
            page = next
            try Task.checkCancellation()
        }
        let taxonomy = arrivals.isEmpty ? nil : try await client.taxonomy()
        var refreshedDetail: Briefing?
        var missing = deleted
        if let opened, changed.contains(opened), !deleted.contains(opened) {
            do { refreshedDetail = try await client.detail(opened) }
            catch { if isMissing(error) { missing.insert(opened) } else { throw error } }
        }
        try Task.checkCancellation()
        guard connected, active, sync == syncGeneration, query == queryGeneration,
              selection == filter, epoch == contentEpoch, !loading, !mutating else { return false }
        // No state is published before all requests and generation checks complete.
        items = refreshed.filter { !missing.contains($0.id) }.map(applyingKnownState).filter { matchesView($0.state) }
        snapshotExcludedIDs = Set(refreshed.map(\.id)).subtracting(items.map(\.id))
        nextCursor = page.nextCursor; total = max(0, page.total - snapshotExcludedIDs.count)
        resultStatus = .ready(selection); paginationError = nil
        if let taxonomy { terms = taxonomy }
        for id in missing { removeContent(id) }
        if selectedID == opened, detailGeneration == detailToken, let refreshedDetail {
            detailGeneration = UUID(); detail = applyingKnownState(refreshedDetail); loadingDetail = false
        }
        for item in items { stateOverrides[item.id] = item.state }
        let visible = Set(items.map(\.id))
        arrivalSequences = arrivalSequences.filter { visible.contains($0.key) }
        arrivalSequences.merge(arrivals.filter { visible.contains($0.key) }) { _, latest in latest }
        if !arrivals.isEmpty {
            arrivalTask?.cancel()
            arrivalTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(9))
                guard let self, !Task.isCancelled else { return }
                self.arrivalSequences = [:]
            }
        }
        banner = nil
        return true
    }

    private func stopSync() {
        syncGeneration = UUID(); syncing = false
        syncTask?.cancel(); syncTask = nil
        arrivalTask?.cancel(); arrivalTask = nil
    }

    private var active = true

    /// Desktop retains its existing always-active policy. Mobile gates timers by scene phase.
    public func setActive(_ value: Bool) async {
        guard active != value else { return }
        active = value
        if !value { stopSync(); return }
        guard connected else { return }
        await pollSync()
        if active && connected { startSync() }
    }


}

extension WorkspaceModel {
    public func isArrived(_ id: String) -> Bool { arrivalSequences[id] != nil }
}

private extension NSError {
    var underlyingURLError: URLError? {
        (userInfo[NSUnderlyingErrorKey] as? URLError) ?? (self as? URLError)
    }
}
