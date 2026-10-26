// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedClientState
import MeltedCore
import MeltedRendering
import MeltedDesignSystem

struct ContentActions: View {
    @ObservedObject var model: WorkspaceModel
    let item: Briefing
    let open: (() -> Void)?
    let external: (URL) -> Void
    var body: some View {
        Button(item.state.read ? "标为未读" : "标为已读", systemImage: item.state.read ? "circle" : "checkmark.circle.fill") {
            Task { await model.updateState(for: item, read: !item.state.read) }
        }.disabled(model.mutating).accessibilityIdentifier("row-read-" + item.id)
        Button(item.state.saved ? "取消收藏" : "收藏", systemImage: item.state.saved ? "bookmark.slash" : "bookmark.fill") {
            Task { await model.updateState(for: item, saved: !item.state.saved) }
        }.disabled(model.mutating).accessibilityIdentifier("row-save-" + item.id)
        Divider()
        if let open { Button("打开", systemImage: "arrow.right.circle", action: open) }
        if let url = SafeLinks.url(model.serverAddress + "/briefings/" + item.id) {
            Button("在浏览器中打开", systemImage: "safari") { external(url) }
        }
        Button("复制标题", systemImage: "doc.on.doc") { UIPasteboard.general.string = item.title }
            .accessibilityIdentifier("row-copy-" + item.id)
    }
}

struct WorkspaceBanner: View {
    let message: String
    let retry: () -> Void
    let dismiss: () -> Void
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: MeltedReading.headingBodySpacing) {
            Text(message).meltedFont(.control).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(action: retry) { Text("重新加载").frame(minHeight: MeltedMobileLayout.minimumTouchTarget).contentShape(Rectangle()) }
                Button(action: dismiss) { Text("知道了").frame(minHeight: MeltedMobileLayout.minimumTouchTarget).contentShape(Rectangle()) }
            }.meltedFont(.control)
        }.padding(MeltedMobileLayout.contentInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MeltedPalette(scheme).surface)
            .accessibilityIdentifier("workspace-banner")
    }
}
