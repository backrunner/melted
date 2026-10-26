// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedCore
import MeltedClientState
import MeltedDesignSystem

struct ServerConfirmationView: View {
    @ObservedObject var model: WorkspaceModel
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: MeltedConnection.sectionSpacing) {
            Text(model.failure?.kind == .sessionExpired ? "重新登录" : "确认服务器")
                .meltedFont(.title, weight: .semibold).accessibilityAddTraits(.isHeader)
            Text(model.serverAddress).meltedFont(.metadata).textSelection(.enabled)
                .foregroundStyle(MeltedPalette(scheme).secondary)
            Button("更换服务器") { model.resetConnection() }
                .frame(minHeight: MeltedMobileLayout.minimumTouchTarget)
                .disabled(model.connecting).accessibilityIdentifier("change-server")
            if let discovery = model.discovery, let manifest = model.manifest {
                VStack(alignment: .leading, spacing: MeltedReading.blockInset) {
                    Text("运营者").meltedFont(.metadata)
                    Text(discovery.operator.name).meltedFont(.section, weight: .semibold)
                    Text(manifest.description).meltedFont(.control)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(MeltedReading.blockInset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(MeltedPalette(scheme).surface, in: RoundedRectangle(cornerRadius: MeltedNoticeMetrics.cornerRadius))
                .accessibilityIdentifier("server-discovery")
                if let failure = model.failure { ConnectionFailure(failure: failure) }
                if let method = model.authenticationMethod {
                    Toggle(isOn: $model.acceptedServer) {
                        VStack(alignment: .leading, spacing: MeltedReading.headingBodySpacing) {
                            Text("我信任这台服务器").meltedFont(.control, weight: .medium)
                            Text("账户信息将由此服务器处理").meltedFont(.metadata)
                        }
                    }.tint(MeltedPalette(scheme).accent)
                        .disabled(model.connecting).accessibilityIdentifier("trust-server")
                    if discovery.auth.supportedMethods.count > 1 {
                        Picker("登录方式", selection: Binding(get: { method }, set: model.selectAuthenticationMethod)) {
                            ForEach(discovery.auth.supportedMethods) { Text($0.title).tag($0) }
                        }.pickerStyle(.menu).meltedFont(.control)
                            .frame(minHeight: MeltedMobileLayout.minimumTouchTarget)
                            .disabled(model.connecting).accessibilityIdentifier("auth-method")
                    }
                    CredentialForm(model: model, method: method).id(method)
                    if method == .key, discovery.registration == "closed" {
                        Text("仅限已有身份密钥登录").meltedFont(.metadata)
                    }
                } else {
                    Text("服务器没有提供此版本支持的登录方式").meltedFont(.control)
                    Button("重新获取登录方式") { Task { await model.discover() } }
                        .frame(minHeight: MeltedMobileLayout.minimumTouchTarget)
                }
            }
        }.transaction { $0.animation = nil }
    }
}
