// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedClientState
import MeltedDesignSystem

struct SettingsView: View {
    @ObservedObject var model: WorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @AppStorage("appearance") private var appearance = "system"
    @AppStorage("readingScale") private var readingScale = 1.0
    @AppStorage("showLibraryStatusBar") private var showStatus = true
    @State private var loggingOut = false
    var body: some View {
        Form {
            Section("外观") {
                Picker("主题", selection: $appearance) { Text("自动").tag("system"); Text("浅色").tag("light"); Text("深色").tag("dark") }
                LabeledContent("阅读字号", value: "\(Int(readingScale * 100))%")
                Slider(value: $readingScale, in: 1...2, step: 0.1).accessibilityLabel("阅读字号")
                Toggle("显示列表底栏", isOn: $showStatus)
            }
            Section("账户") {
                LabeledContent("服务器") { Text(model.serverAddress).textSelection(.enabled) }
                if let discovery = model.discovery { LabeledContent("运营者", value: discovery.operator.name) }
                LabeledContent("登录方式", value: identity)
                if let banner = model.banner { Text(banner).foregroundStyle(MeltedPalette(scheme).danger) }
                Button(loggingOut ? "正在退出…" : "退出登录", role: .destructive) {
                    loggingOut = true
                    Task { await model.logout(); loggingOut = false; if !model.connected { dismiss() } }
                }.disabled(loggingOut || model.connecting).accessibilityIdentifier("logout")
            }
        }
        .scrollContentBackground(.hidden).background(MeltedPalette(scheme).canvas)
        .navigationTitle("设置").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
    }
    private var identity: String {
        switch model.identityStorage {
        case "local": model.platform.localIdentityTitle
        case "keychain": "可同步钥匙串"
        case "password": "账号密码"
        case "api_key": "API Key"
        case "browser": "浏览器登录"
        default: "本机会话"
        }
    }
}
