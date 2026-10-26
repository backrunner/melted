// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedClientState
import MeltedDesignSystem
import MeltedRendering
import MeltedFeatures

struct ReaderView: View {
    @ObservedObject var model: WorkspaceModel
    let id: String
    @AppStorage("readingScale") private var readingScale = 1.0
    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var externalURL: URL?

    var body: some View {
        MeltedScreen {
            VStack(spacing: 0) {
                if let banner = model.banner {
                    WorkspaceBanner(message: banner, retry: { Task { await model.select() } }, dismiss: model.dismissBanner)
                }
                if let item = model.detail, item.id == id {
                    ReadingDocumentView(item: item, compact: true, scale: readingScale, mutating: model.mutating,
                                        termName: model.termName,
                                        toggleSaved: { Task { await model.updateState(for: item, saved: !item.state.saved) } },
                                        openSource: { externalURL = $0 })
                    .id(item.id)
                } else if model.loadingDetail {
                    ProgressView("正在载入内容…").frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    EmptyState(icon: "book", title: "内容暂不可用", description: "重新加载，或返回列表选择其他内容",
                               action: { Task { await model.select() } }, actionLabel: "重试")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }.background(MeltedPalette(scheme).surface)
        }
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("reader")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let item = model.detail, item.id == id {
                    Menu {
                        ContentActions(model: model, item: item, open: nil, external: { externalURL = $0 })
                    } label: { Label("更多", systemImage: "ellipsis") }
                    .accessibilityIdentifier("reader-more")
                }
            }
        }
        .environment(\.openURL, OpenURLAction { url in
            guard let safe = SafeLinks.url(url.absoluteString) else { return .discarded }
            externalURL = safe; return .handled
        })
        .confirmationDialog("在浏览器中打开来源？", isPresented: Binding(get: { externalURL != nil }, set: { if !$0 { externalURL = nil } })) {
            if let url = externalURL { Button("打开链接") { openURL(url); externalURL = nil } }
            Button("取消", role: .cancel) { externalURL = nil }
        } message: { Text(externalURL?.absoluteString ?? "") }
        .task(id: id) { model.selectedID = id; await model.select() }
        .onChange(of: model.selectedID) { _, value in if value == nil { dismiss() } }
        .onDisappear { if model.selectedID == id { model.closeDetail() } }
    }
}
