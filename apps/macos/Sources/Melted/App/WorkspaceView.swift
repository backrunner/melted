// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import MeltedClientState
import SwiftUI
import MeltedCore
import MeltedDesignSystem

struct WorkspaceView: View {
    @ObservedObject var model: WorkspaceModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var width: CGFloat = MeltedLayout.initialWidth
    @State private var searchOpen = false

    private var palette: MeltedPalette { MeltedPalette(scheme) }

    var body: some View {
        Group {
            if model.connected {
                MeltedScreen {
                    VStack(spacing: 0) {
                        // A failure while reading keeps the loaded content and explains itself here.
                        if let banner = model.banner {
                            MeltedNotice(
                                tone: .attention,
                                title: banner,
                                actions: [.init("重新加载", prominent: true) { Task { await model.reload() } },
                                          .init("知道了") { model.dismissBanner() }]
                            )
                            .padding(.horizontal, 16)
                            .padding(.top, 10)
                            .transition(.opacity.combined(with: .offset(y: -8)))
                        }

                        if width >= MeltedLayout.splitMinimum {
                            HSplitView {
                                ContentListView(model: model).frame(minWidth: 280, idealWidth: MeltedLayout.listIdeal, maxWidth: 360)
                                ReaderView(model: model, compact: false).frame(minWidth: 440, maxWidth: .infinity)
                            }
                        } else {
                            ZStack {
                                // Preserve the native scroll view and its offset while reading.
                                ContentListView(model: model)
                                    .opacity(model.selectedID == nil ? 1 : 0)
                                    .allowsHitTesting(model.selectedID == nil)
                                    .accessibilityHidden(model.selectedID != nil)
                                if model.selectedID != nil {
                                    ReaderView(model: model, compact: true)
                                }
                            }
                        }
                    }
                }
                .animation(reduceMotion ? nil : MeltedMotion.content, value: model.banner)
            } else { ConnectionView(model: model) }
        }
        .background(GeometryReader { proxy in Color.clear.onAppear { width = proxy.size.width }.onChange(of: proxy.size.width) { _, value in width = value } })
        .toolbar { if model.connected { WorkspaceToolbar(model: model, width: width, searchOpen: $searchOpen) } }
        .toolbarRole(.editor)
        .sheet(isPresented: $searchOpen) {
            SearchPalette(model: model) { searchOpen = false }
                .frame(width: min(560, max(320, width - 64)))
                .modifier(SearchPresentationSizing())
        }
        .task(id: model.filter) { if model.connected { await model.reload() } }
        .task(id: model.selectedID) { await model.select() }
        .onChange(of: model.searchRequest) { _, _ in if model.connected { searchOpen = true } }
        .onChange(of: model.connected) { _, connected in if !connected { searchOpen = false } }
    }

}

private struct SearchPresentationSizing: ViewModifier {
    @State private var height: CGFloat?

    func body(content: Content) -> some View {
        // Propagate the ideal content height to the sheet's size constraints.
        // A fixedSize alone leaves AppKit using the height from first presentation.
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
            .frame(height: height)
    }
}
