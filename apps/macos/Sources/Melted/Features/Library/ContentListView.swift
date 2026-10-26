// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import MeltedClientState
import SwiftUI
import MeltedCore
import MeltedDesignSystem

struct ContentListView: View {
    @ObservedObject var model: WorkspaceModel
    @AppStorage("showLibraryStatusBar") private var showLibraryStatusBar = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollContentFrame: CGRect = .zero
    @State private var sectionHeaderHeight: CGFloat = 0
    private var palette: MeltedPalette { MeltedPalette(scheme) }
    var body: some View {
        VStack(spacing: 0) {
            if model.loading && model.items.isEmpty {
                LoadingState("正在载入资讯…")
            } else if model.items.isEmpty {
                emptyState
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                GeometryReader { viewport in
                    ScrollView {
                        LazyVStack(spacing: 2, pinnedViews: [.sectionHeaders]) {
                            ForEach(groupedItems, id: \.section) { group in
                                Section {
                                    ForEach(group.items) { item in
                                        Button {
                                            guard model.selectedID != item.id else { return }
                                            model.selectedID = item.id
                                        } label: {
                                            ContentRowView(
                                                item: item,
                                                category: model.termName(item.categoryId),
                                                isSelected: model.selectedID == item.id
                                            )
                                        }
                                        .buttonStyle(ContentRowButtonStyle())
                                        .focusEffectDisabled()
                                        // A row delivered by the latest sync is highlighted until it settles.
                                        .meltedArrivalHighlight(model.arrivalSequences[item.id])
                                        .contextMenu {
                                            ContentRowActions(model: model, item: item)
                                        }
                                        .padding(.horizontal, 10)
                                        .transition(reduceMotion ? .identity : .opacity)
                                        .modifier(scrollFade(viewportHeight: viewport.size.height))
                                    }
                                } header: {
                                    sectionHeader(group.section)
                                }
                            }

                            if model.nextCursor != nil {
                                Button {
                                    Task { await model.loadMore() }
                                } label: {
                                    HStack(spacing: 8) {
                                        if model.loading {
                                            ProgressView()
                                                .controlSize(.small)
                                                .tint(palette.accent)
                                        }
                                        Text("载入更多")
                                            .font(.system(size: 13, weight: .medium))
                                    }
                                    .foregroundStyle(palette.accent)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 16)
                                }
                                .buttonStyle(.plain)
                                .disabled(model.loading)
                                .padding(.top, 12)
                                .modifier(scrollFade(viewportHeight: viewport.size.height))
                            }
                        }
                        .padding(.bottom, 12)
                        .onGeometryChange(for: CGRect.self) { content in
                            content.frame(in: .named("libraryScroll"))
                        } action: { scrollContentFrame = $0 }
                        // Feedback belongs to delivered rows, never the entire list layout.
                    }
                    .coordinateSpace(name: "libraryScroll")
                    .onPreferenceChange(LibraryHeaderHeightKey.self) { sectionHeaderHeight = $0 }
                    // Keep rows from drawing under the transparent title bar; the pinned header is the top edge.
                    .clipped()
                }
            }

            if showLibraryStatusBar {
                LibraryStatusBar(total: model.total, loading: model.loading)
            }
        }
        .background(palette.canvas)
    }

    private func scrollFade(viewportHeight: CGFloat) -> ScrollEdgeFade {
        ScrollEdgeFade(coordinateSpace: "libraryScroll", viewportHeight: viewportHeight,
                       topInset: sectionHeaderHeight, hiddenAbove: -scrollContentFrame.minY,
                       hiddenBelow: scrollContentFrame.maxY - viewportHeight)
    }

    @ViewBuilder
    private var emptyState: some View {
        let searching = !model.filter.q.isEmpty || !model.filter.categoryIds.isEmpty || !model.filter.tagIds.isEmpty || !model.filter.subjectIds.isEmpty
        switch (searching, model.filter.view) {
        case (true, _):
            EmptyState(icon: "line.3.horizontal.decrease", title: "没有匹配的内容", description: "换个关键词，或减少筛选条件",
                       action: { model.filter.q = ""; model.filter.categoryIds = []; model.filter.tagIds = []; model.filter.subjectIds = [] }, actionLabel: "清除搜索与筛选")
        case (false, "unread"):
            EmptyState(icon: "checkmark", title: "没有未读内容", description: "切换到“全部”查看已读内容")
        case (false, "saved"):
            EmptyState(icon: "bookmark", title: "还没有收藏", description: "打开内容后点击“收藏”")
        default:
            EmptyState(icon: "tray", title: "还没有资讯", description: "按 ⌘R 刷新列表")
        }
    }

    /// Opaque and full-width so rows never show through around or behind it while pinned.
    private func sectionHeader(_ section: BriefingTimeSection) -> some View {
        Text(section.rawValue)
            .font(.system(size: MeltedType.metadata, weight: .semibold))
            .foregroundStyle(palette.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 26)
            .padding(.top, 12)
            .padding(.bottom, 6)
            .background(palette.canvas)
            .background {
                GeometryReader { header in
                    Color.clear.preference(key: LibraryHeaderHeightKey.self, value: header.size.height)
                }
            }
            .accessibilityAddTraits(.isHeader)
    }

    private var groupedItems: [(section: BriefingTimeSection, items: [Briefing])] {
        BriefingTimeSection.groups(model.items)
    }

}

private struct LibraryHeaderHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}
