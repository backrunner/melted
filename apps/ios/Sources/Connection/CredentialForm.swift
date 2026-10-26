// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedCore
import MeltedClientState
import MeltedDesignSystem

struct CredentialForm: View {
    @ObservedObject var model: WorkspaceModel
    let method: AuthenticationMethod
    @State private var username = ""
    @State private var secret = ""
    @State private var operation: Task<Void, Never>?
    @FocusState private var focused: Field?
    @Environment(\.scenePhase) private var phase
    private enum Field { case username, secret }
    private var ready: Bool {
        guard model.acceptedServer, !model.connecting else { return false }
        switch method {
        case .password: return !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !secret.isEmpty
        case .apiKey: return !secret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default: return true
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: MeltedReading.blockInset) {
            if method == .password {
                MobileField("账号") {
                    TextField("账号", text: $username).textContentType(.username)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .focused($focused, equals: .username).submitLabel(.next)
                        .onSubmit { focused = .secret }.accessibilityIdentifier("username")
                }.disabled(!model.acceptedServer || model.connecting)
            }
            if method == .password || method == .apiKey {
                MobileField(method == .password ? "密码" : "API Key") {
                    SecureField(method == .password ? "密码" : "API Key", text: $secret)
                        .textContentType(method == .password ? .password : nil)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .focused($focused, equals: .secret).submitLabel(.go)
                        .onSubmit { submit() }.accessibilityIdentifier("login-secret")
                }.disabled(!model.acceptedServer || model.connecting)
            }
            Button { submit() } label: {
                MobileActionLabel(title: model.connecting ? "正在登录…" : method == .browser ? "浏览器登录" : "登录", busy: model.connecting)
            }.buttonStyle(MeltedPrimaryButtonStyle()).disabled(!ready).accessibilityIdentifier("login")
            if method == .key, model.localCredentialOption {
                Text("本机凭据仅保存在这台 iPhone，不跨设备同步").meltedFont(.metadata)
                Button { submit(localOnly: true) } label: { MobileActionLabel(title: "使用本机凭据继续") }
                    .buttonStyle(MeltedSecondaryButtonStyle()).disabled(!ready)
                    .accessibilityIdentifier("login-local")
            }
            if model.connecting {
                Button("取消登录") { operation?.cancel(); model.cancelConnection(); secret = "" }
                    .frame(minHeight: MeltedMobileLayout.minimumTouchTarget)
                    .accessibilityIdentifier("cancel-login")
            }
        }
        .onChange(of: model.acceptedServer) { _, accepted in if !accepted { secret = ""; focused = nil } }
        .onChange(of: phase) { _, value in if value == .background { secret = ""; focused = nil } }
        .onDisappear {
            secret = ""; username = ""; focused = nil
            // Successful login removes this form while loadInitial is still in progress.
            if !model.connected { operation?.cancel() }
        }
    }
    private func submit(localOnly: Bool = false) {
        guard ready else { return }
        let credential: LoginCredential?
        switch method {
        case .password: credential = .password(username: username, password: secret)
        case .apiKey: credential = .apiKey(secret)
        default: credential = nil
        }
        secret = ""; focused = nil
        operation = Task { await model.login(localOnly: localOnly, credential: credential) }
    }
}
