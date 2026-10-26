// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import MeltedClientState
import SwiftUI
import MeltedCore
import MeltedDesignSystem

struct SearchPalette: View {
    @ObservedObject var model: WorkspaceModel
    let close: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var input: String
    @State private var highlighted: SearchPaletteEntry?
    @State private var hovered: SearchPaletteEntry?
    @State private var keyboardScrollRequest = 0
    @State private var focusRequest = 0

    init(model: WorkspaceModel, close: @escaping () -> Void) {
        self.model = model; self.close = close
        _input = State(initialValue: model.filter.q)
    }
    private var palette: MeltedPalette { MeltedPalette(scheme) }
    private let kinds = [("category", "分类"), ("tag", "标签"), ("subject", "关注")]
    private var query: (kind: String?, text: String) {
        let parts = input.replacingOccurrences(of: "：", with: ":").split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        if parts.count == 2, let kind = kinds.first(where: { $0.1 == parts[0].trimmingCharacters(in: .whitespaces) }) {
            return (kind.0, parts[1].trimmingCharacters(in: .whitespaces))
        }
        return (nil, input.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    private var suggestions: [Term] {
        kinds.flatMap { kind, _ in model.terms.filter {
            $0.kind == kind && (query.kind == nil || query.kind == kind) && (query.text.isEmpty || $0.name.localizedCaseInsensitiveContains(query.text))
        } }
    }
    private var selected: [Term] { model.terms.filter { model.selectedTerms($0.kind).contains($0.id) } }
    private var hasCriteria: Bool { !input.isEmpty || !selected.isEmpty }
    private var showsContent: Bool { query.kind == nil && (!query.text.isEmpty || !selected.isEmpty) }
    private var results: [Briefing] { showsContent && model.hasCurrentResults ? model.items : [] }
    private var entries: [SearchPaletteEntry] {
        let terms = suggestions.map { SearchPaletteEntry.term($0.id) }
        guard showsContent else { return terms }
        var content = results.map { SearchPaletteEntry.content($0.id) }
        if model.currentResultError != nil { content.append(.retry) }
        else if model.hasCurrentResults, model.nextCursor != nil { content.append(.more) }
        return content + terms
    }
    private var resultSummary: String {
        if let kind = query.kind { return "\(suggestions.count) 个\(kindName(kind))建议" }
        guard showsContent else { return "输入关键词或选择筛选" }
        if model.currentResultError != nil { return "搜索失败" }
        guard model.hasCurrentResults else { return "正在搜索…" }
        if model.loading { return "正在载入更多…" }
        if model.nextCursor != nil { return "\(model.total) 条结果，已显示 \(model.items.count) 条" }
        return "\(model.total) 条结果"
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(palette.secondary)
                    .accessibilityHidden(true)
                NativeSearchField(
                    text: $input,
                    focusRequest: focusRequest,
                    focusOnAppear: true,
                    prominent: true,
                    onSubmit: submit,
                    onCancel: close,
                    onMove: move
                )
                .frame(height: 34)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            if !selected.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(selected) { term in chip(term) }
                    }
                    .padding(.horizontal, 18)
                }
                .frame(height: 24)
                .padding(.bottom, 12)
                .transition(.opacity)
            }

            Rectangle().fill(palette.separator).frame(height: 1)
            ScrollViewReader { proxy in
                MeltedScrollView {
                    VStack(alignment: .leading, spacing: 1) {
                        Color.clear.frame(height: 0).id("search-top")
                        if showsContent { contentResults }
                        termSuggestions
                    }
                    .padding(8)
                }
                .frame(maxHeight: 280)
                .fixedSize(horizontal: false, vertical: true)
                .onChange(of: keyboardScrollRequest) { _, _ in
                    // Keep keyboard selection clear of the edge fade. Hovering a
                    // result should never move the list under the pointer.
                    if let highlighted { proxy.scrollTo(highlighted, anchor: .center) }
                }
                .onChange(of: input) { _, _ in proxy.scrollTo("search-top", anchor: .top) }
                .onChange(of: model.filter) { _, _ in proxy.scrollTo("search-top", anchor: .top) }
            }

            Rectangle().fill(palette.separator).frame(height: 1)
            HStack(spacing: 12) {
                if showsContent && (model.loading || (!model.hasCurrentResults && model.currentResultError == nil)) {
                    ProgressView().controlSize(.small)
                }
                Text(resultSummary)
                    .font(.system(size: MeltedType.metadata))
                    .foregroundStyle(palette.secondary)
                    .monospacedDigit()
                if hasCriteria {
                    Button("清除") {
                        withAnimation(reduceMotion ? nil : MeltedMotion.content) {
                            model.filter.q = ""; model.filter.categoryIds = []; model.filter.tagIds = []; model.filter.subjectIds = []
                            input = ""
                        }
                        focusRequest += 1
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: MeltedType.metadata, weight: .medium))
                    .foregroundStyle(palette.accent)
                }
                Spacer()
                Button(action: close) {
                    Text("完成")
                        .frame(minHeight: MeltedPanelMetrics.controlHeight)
                }
                .buttonStyle(MeltedPrimaryButtonStyle())
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
        }
        .foregroundStyle(palette.text)
        .background(.regularMaterial, in: shape)
        .overlay { shape.strokeBorder(palette.separator, lineWidth: 1) }
        .shadow(color: .black.opacity(scheme == .dark ? 0.45 : 0.10), radius: 24, y: 12)
        .animation(reduceMotion ? nil : MeltedMotion.content, value: selected.map(\.id))
        .onChange(of: input) { _, value in model.filter.q = query.kind == nil ? value : ""; highlighted = nil }
        .onChange(of: model.filter) { _, _ in highlighted = nil }
        .onChange(of: entries) { _, values in
            if let highlighted, !values.contains(highlighted) { self.highlighted = nil }
            if let hovered, !values.contains(hovered) { self.hovered = nil }
        }
        .onExitCommand(perform: close)
        .accessibilityAddTraits(.isModal)
    }

    private func chip(_ term: Term) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : MeltedMotion.content) { model.toggle(term.id, kind: term.kind) }
            focusRequest += 1
        } label: {
            HStack(spacing: 5) {
                Text(term.name)
                Image(systemName: "xmark")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(palette.secondary)
            }
            .font(.system(size: MeltedType.metadata, weight: .medium))
            .foregroundStyle(palette.text)
            .padding(.leading, 10)
            .padding(.trailing, 8)
            .frame(height: 24)
            .background(palette.selection, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("移除\(kindName(term.kind))：\(term.name)")
        .accessibilityLabel("移除\(kindName(term.kind))：\(term.name)")
    }

    @ViewBuilder
    private var termSuggestions: some View {
        if suggestions.isEmpty, let kind = query.kind {
            message("没有匹配的\(kindName(kind))")
        } else {
            ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, term in
                if index == 0 || suggestions[index - 1].kind != term.kind {
                    sectionHeading("\(kindName(term.kind))建议")
                }
                suggestionRow(term).id(SearchPaletteEntry.term(term.id))
            }
        }
    }

    @ViewBuilder
    private var contentResults: some View {
        sectionHeading("内容")
        if let error = model.currentResultError {
            message(error)
            actionRow("重新搜索", entry: .retry) { Task { await model.reload() } }
        } else if !model.hasCurrentResults {
            message("正在搜索…")
        } else if results.isEmpty {
            message("没有匹配的内容")
        } else {
            ForEach(results) { item in
                let entry = SearchPaletteEntry.content(item.id)
                Button { open(item.id) } label: {
                    SearchResultRow(item: item, category: model.termName(item.categoryId),
                                    highlighted: highlighted == entry, hovered: hovered == entry)
                }
                .buttonStyle(ContentRowButtonStyle())
                .onHover { hover(entry, active: $0) }
                .id(entry)
            }
            if let error = model.paginationError { message(error) }
            if model.nextCursor != nil {
                actionRow(model.loading ? "正在载入更多…" : (model.paginationError == nil ? "载入更多" : "重试载入更多"), entry: .more) {
                    Task { await loadMore() }
                }
                .disabled(model.loading)
            }
        }
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: MeltedType.metadata, weight: .semibold))
            .foregroundStyle(palette.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .accessibilityAddTraits(.isHeader)
    }

    private func message(_ text: String) -> some View {
        Text(text)
            .font(.system(size: MeltedType.control))
            .foregroundStyle(palette.secondary)
            .frame(maxWidth: .infinity)
            .padding(16)
    }

    private func actionRow(_ title: String, entry: SearchPaletteEntry, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: MeltedType.control, weight: .medium))
                .foregroundStyle(palette.accent)
                .frame(maxWidth: .infinity, minHeight: MeltedPanelMetrics.controlHeight)
                .background(highlighted == entry || hovered == entry ? palette.selection : .clear,
                            in: RoundedRectangle(cornerRadius: MeltedReading.cornerRadius))
                .contentShape(Rectangle())
        }
        .buttonStyle(ContentRowButtonStyle())
        .onHover { hover(entry, active: $0) }
        .id(entry)
    }

    private func suggestionRow(_ term: Term) -> some View {
        let isOn = model.selectedTerms(term.kind).contains(term.id)
        return Button { choose(term) } label: {
            HStack(spacing: 10) {
                Text(term.name)
                    .font(.system(size: MeltedType.control, weight: isOn ? .semibold : .regular))
                    .foregroundStyle(palette.text)
                Spacer(minLength: 8)
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.accent)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(highlighted == .term(term.id) || hovered == .term(term.id) ? palette.selection : .clear,
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover(.term(term.id), active: $0) }
        .accessibilityLabel("\(kindName(term.kind))：\(term.name)")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func kindName(_ kind: String) -> String { kinds.first { $0.0 == kind }?.1 ?? "筛选" }
    private func choose(_ term: Term) {
        withAnimation(reduceMotion ? nil : MeltedMotion.content) {
            model.toggle(term.id, kind: term.kind)
        }
        input = ""; model.filter.q = ""; highlighted = nil; focusRequest += 1
    }
    private func submit() {
        // Typing Return completes the search unless arrow keys selected an entry.
        // Pointer hover is visual feedback, not a keyboard selection.
        guard let target = highlighted, entries.contains(target) else { close(); return }
        switch target {
        case let .term(id): if let term = suggestions.first(where: { $0.id == id }) { choose(term) }
        case let .content(id): open(id)
        case .more: Task { await loadMore() }
        case .retry: Task { await model.reload() }
        }
    }
    private func open(_ id: String) {
        guard model.hasCurrentResults, results.contains(where: { $0.id == id }) else { return }
        if model.selectedID == id, model.detail == nil { Task { await model.select() } }
        model.selectedID = id
        close()
    }
    private func loadMore() async {
        guard !model.loading else { return }
        let selection = model.filter
        let previousIDs = Set(results.map(\.id))
        let selectNewResult = highlighted == .more
        await model.loadMore()
        if selectNewResult, selection == model.filter,
           let next = results.first(where: { !previousIDs.contains($0.id) }) {
            highlighted = .content(next.id)
            keyboardScrollRequest += 1
        }
    }
    private func move(_ amount: Int) {
        highlighted = SearchPaletteEntry.moved(from: highlighted, by: amount, in: entries)
        keyboardScrollRequest += 1
    }
    private func hover(_ entry: SearchPaletteEntry, active: Bool) {
        if active { hovered = entry }
        else if hovered == entry { hovered = nil }
    }
}
