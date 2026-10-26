// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Combine
import MeltedCore

@MainActor public final class ServerCredentialsModel: ObservableObject {
    public let section: ServerCredentialSection
    private let client: any ServerCredentialsClient
    @Published public var values: [String: String] = [:]
    @Published public var clearing = Set<String>()
    @Published public private(set) var status: ServerCredentialStatus?
    @Published public private(set) var busy = false
    @Published public private(set) var error: String?
    @Published public private(set) var conflict = false
    private var requestChanges: [String: ServerCredentialChange]?
    private var requestVersion: Int?
    private var requestID = UUID().uuidString
    public init(client: any ServerCredentialsClient, section: ServerCredentialSection) { self.client = client; self.section = section }
    public var changes: [String: ServerCredentialChange] {
        Dictionary(uniqueKeysWithValues: section.fields.compactMap { field in
            if clearing.contains(field.id) { return (field.id, .clear) }
            guard let value = values[field.id], !value.isEmpty else { return nil }
            return (field.id, .replace(value))
        })
    }
    public var dirty: Bool { !changes.isEmpty }
    public var valid: Bool { changes.values.allSatisfy(\.valid) }
    public func load() async {
        guard !busy else { return }; busy = true; error = nil
        defer { busy = false }
        do { let result = try await client.serverCredentials(section); guard result.supported else { throw APIError.incompatible }; status = result; conflict = false; requestChanges = nil; requestVersion = nil }
        catch is CancellationError {} catch { self.error = Self.message(error) }
    }
    public func save() async {
        guard !busy, !conflict, dirty, valid, let status else { return }
        let submitted = changes
        if requestChanges != submitted || requestVersion != status.version { requestChanges = submitted; requestVersion = status.version; requestID = UUID().uuidString }
        busy = true; error = nil; defer { busy = false }
        do {
            let result = try await client.saveServerCredentials(section, version: status.version, changes: submitted, requestID: requestID)
            guard result.supported, result.version == status.version + 1 else { throw APIError.incompatible }
            self.status = result; erase(); conflict = false
        } catch is CancellationError {} catch {
            if case APIError.response(409, _) = error { conflict = true }
            self.error = Self.message(error)
        }
    }
    public func erase() { values = [:]; clearing = []; requestChanges = nil; requestVersion = nil }
    public static func message(_ error: Error) -> String {
        if case APIError.response(403, _) = error { return "当前账户无权配置此凭据，请重新加载服务器设置" }
        if case APIError.response(409, _) = error { return "凭据已在其他位置更新，输入已保留；获取最新版本后再保存" }
        if case APIError.response(503, _) = error { return "服务器凭据存储暂不可用，请联系管理员" }
        if case APIError.response(400, _) = error { return "密钥格式不符合服务器要求" }
        if error is URLError { return "无法连接服务器，输入已保留，可重试" }
        return "凭据操作未完成，请重试或重新加载服务器设置"
    }
}

