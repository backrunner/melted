// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedClientState
import MeltedDesignSystem

struct SearchView: View {
    @ObservedObject var model: WorkspaceModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var query = ""
    var body: some View {
        Form {
            Section("关键词") {
                TextField("搜索内容", text: $query).submitLabel(.search)
                    .onSubmit(apply).accessibilityIdentifier("search-query")
                Button("清除关键词") { query = ""; model.filter.q = "" }
            }
            ForEach(["category", "tag", "subject"], id: \.self) { kind in
                let terms = model.terms.filter { $0.kind == kind }
                if !terms.isEmpty {
                    Section(kind == "category" ? "分类" : kind == "tag" ? "标签" : "关注主题") {
                        ForEach(terms) { term in
                            Toggle(term.name, isOn: Binding(get: { model.selectedTerms(kind).contains(term.id) }, set: { _ in model.toggle(term.id, kind: kind) }))
                        }
                    }
                }
            }
            Button("清除搜索与筛选") {
                query = ""; model.filter.q = ""; model.filter.categoryIds = []; model.filter.tagIds = []; model.filter.subjectIds = []
            }
        }
        .scrollContentBackground(.hidden).background(MeltedPalette(scheme).canvas)
        .navigationTitle("搜索").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成", action: apply) } }
        .onAppear { query = model.filter.q }
    }
    private func apply() { model.filter.q = query; dismiss() }
}
