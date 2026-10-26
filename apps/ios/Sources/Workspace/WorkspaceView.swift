// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedCore
import MeltedClientState
import MeltedDesignSystem
import MeltedRendering

struct WorkspaceView: View {
    @ObservedObject var model: WorkspaceModel
    @Environment(\.colorScheme) private var scheme
    @AppStorage("showLibraryStatusBar") private var showStatus = true
    @State private var path: [String] = []
    @State private var sheet: Sheet?
    @State private var externalURL: URL?
    @State private var visibleID: String?
    @Environment(\.openURL) private var openURL
    private enum Sheet: String, Identifiable { case search, settings; var id: String { rawValue } }

    var body: some View {
        Group {
            if model.connected {
                NavigationStack(path: $path) {
                    MeltedScreen {
                        VStack(spacing: 0) {
                            if let banner = model.banner {
                                WorkspaceBanner(message: banner, retry: { Task { await model.reload() } }, dismiss: model.dismissBanner)
                            }
                            library
                            if showStatus { LibraryStatusBar(total: model.total, loading: model.loading) }
                        }
                    }
                    .navigationTitle("").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Menu {
                                Picker("资讯视图", selection: $model.filter.view) {
                                    Text("全部").tag("all"); Text("未读").tag("unread"); Text("收藏").tag("saved")
                                }
                                Button("刷新", systemImage: "arrow.clockwise") { Task { await model.reload() } }
                            } label: {
                                Label(model.filter.view == "unread" ? "未读" : model.filter.view == "saved" ? "收藏" : "全部", systemImage: "line.3.horizontal.decrease")
                            }.accessibilityIdentifier("library-view")
                        }
                        ToolbarItemGroup(placement: .topBarTrailing) {
                            Button { sheet = .search } label: {
                                if model.filterSummary == "搜索" { Image(systemName: "magnifyingglass") }
                                else { Text(model.filterSummary).lineLimit(1).truncationMode(.tail) }
                            }.accessibilityLabel(model.filterSummary).accessibilityIdentifier("open-search")
                            Button("设置", systemImage: "gearshape") { sheet = .settings }.accessibilityIdentifier("open-settings")
                        }
                    }
                    .navigationDestination(for: String.self) { id in ReaderView(model: model, id: id) }
                    .sheet(item: $sheet) { selected in
                        NavigationStack {
                            switch selected {
                            case .search: SearchView(model: model)
                            case .settings: SettingsView(model: model)
                            }
                        }.tint(MeltedPalette(scheme).accent)
                    }
                }
                .task(id: model.filter) { await model.reload() }
                .onChange(of: path) { _, value in if value.isEmpty { model.closeDetail() } }
            } else {
                ConnectionView(model: model)
            }
        }
        .confirmationDialog("在浏览器中打开？", isPresented: Binding(get: { externalURL != nil }, set: { if !$0 { externalURL = nil } })) {
            if let url = externalURL { Button("打开链接") { openURL(url); externalURL = nil } }
            Button("取消", role: .cancel) { externalURL = nil }
        } message: { Text(externalURL?.absoluteString ?? "") }
        .onChange(of: model.filter) { _, _ in visibleID = nil }
        .tint(MeltedPalette(scheme).accent)
        .onChange(of: model.connected) { _, connected in
            if !connected { path = []; sheet = nil }
        }
    }

    private var library: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2, pinnedViews: [.sectionHeaders]) {
                if model.loading && model.items.isEmpty {
                    ProgressView("正在载入资讯…").frame(maxWidth: .infinity)
                } else if model.items.isEmpty {
                    emptyState.padding(MeltedMobileLayout.contentInset)
                }
                ForEach(BriefingTimeSection.groups(model.items), id: \.section) { group in
                    Section {
                        ForEach(group.items) { item in
                            HStack(spacing: 0) {
                                NavigationLink(value: item.id) {
                                    ContentRowView(item: item, category: model.termName(item.categoryId))
                                }.buttonStyle(.plain).accessibilityIdentifier("article-" + item.id)
                                Menu {
                                    ContentActions(model: model, item: item, open: { path.append(item.id) }, external: { externalURL = $0 })
                                } label: {
                                    Image(systemName: "ellipsis")
                                        .frame(width: MeltedMobileLayout.minimumTouchTarget, height: MeltedMobileLayout.minimumTouchTarget)
                                        .contentShape(Rectangle())
                                }.accessibilityLabel("更多：" + item.title).accessibilityIdentifier("row-more-" + item.id)
                            }
                            .id(item.id)
                            .meltedArrivalHighlight(model.arrivalSequences[item.id])
                            .contextMenu {
                                ContentActions(model: model, item: item, open: { path.append(item.id) }, external: { externalURL = $0 })
                            }
                        }
                    } header: {
                        Text(group.section.rawValue).meltedFont(.metadata, weight: .semibold)
                            .foregroundStyle(MeltedPalette(scheme).secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, MeltedMobileLayout.contentInset)
                            .padding(.vertical, MeltedReading.headingBodySpacing)
                            .background(MeltedPalette(scheme).canvas)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                if model.nextCursor != nil {
                    Button { Task { await model.loadMore() } } label: {
                        HStack {
                            if model.loading { ProgressView() }
                            Text("载入更多")
                        }.frame(maxWidth: .infinity, minHeight: MeltedMobileLayout.minimumTouchTarget)
                    }.disabled(model.loading).accessibilityIdentifier("load-more")
                }
            }.scrollTargetLayout()
                .padding(.vertical, MeltedReading.blockInset)
        }.scrollPosition(id: $visibleID, anchor: .top)
            .refreshable { await model.reload() }
            .accessibilityIdentifier("library")
    }

    @ViewBuilder private var emptyState: some View {
        if !model.filter.q.isEmpty || !model.filter.categoryIds.isEmpty || !model.filter.tagIds.isEmpty || !model.filter.subjectIds.isEmpty {
            EmptyState(icon: "line.3.horizontal.decrease", title: "没有匹配的内容", description: "换个关键词，或减少筛选条件",
                       action: { model.clearSearch() }, actionLabel: "清除搜索与筛选")
        } else if model.filter.view == "unread" {
            EmptyState(icon: "checkmark", title: "没有未读内容", description: "切换到“全部”查看已读内容")
        } else if model.filter.view == "saved" {
            EmptyState(icon: "bookmark", title: "还没有收藏", description: "打开内容后点击“收藏”")
        } else {
            EmptyState(icon: "tray", title: "还没有资讯", description: "下拉或使用视图菜单刷新列表")
        }
    }
}
