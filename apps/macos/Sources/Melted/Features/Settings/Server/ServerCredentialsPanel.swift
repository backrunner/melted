// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import MeltedClientState
import SwiftUI
import MeltedCore
import MeltedDesignSystem

struct ServerCredentialsPanel: View {
    @StateObject private var model: ServerCredentialsModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: String?
    @State private var confirming = false
    @State private var discard = false
    init(client: any ServerCredentialsClient, section: ServerCredentialSection) { _model = StateObject(wrappedValue: ServerCredentialsModel(client: client, section: section)) }
    var body: some View {
        MeltedPanel(model.section.title) { if model.busy { ProgressView().controlSize(.small) } } content: {
            MeltedScrollView {
                VStack(alignment: .leading, spacing: MeltedPanelMetrics.fieldGap) {
                    Text(model.section.description).font(.system(size: MeltedType.control)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    if let status = model.status {
                        ForEach(model.section.fields) { field in
                            VStack(alignment: .leading, spacing: MeltedPanelMetrics.detailGap) {
                                MeltedField(field.label, isFocused: focused == field.id, height: MeltedPanelMetrics.controlHeight) {
                                    SecureField(field.placeholder, text: Binding(get: { model.values[field.id] ?? "" }, set: { model.values[field.id] = $0 }))
                                        .focused($focused, equals: field.id).disabled(model.clearing.contains(field.id))
                                }
                                HStack {
                                    Text(model.clearing.contains(field.id) ? "保存时移除此密钥" : status.configured[field.id] == true ? "已配置，密钥不回显" : "尚未配置").foregroundStyle(.secondary)
                                    Spacer()
                                    if status.configured[field.id] == true {
                                        Button(model.clearing.contains(field.id) ? "保留密钥" : "移除密钥") {
                                            if model.clearing.contains(field.id) { model.clearing.remove(field.id) } else { model.clearing.insert(field.id); model.values[field.id] = "" }
                                        }.buttonStyle(.plain)
                                    }
                                }.font(.system(size: MeltedType.metadata))
                            }
                        }.disabled(model.busy)
                    }
                    if let error = model.error { MeltedNotice(title: error) }
                    if model.status == nil || model.conflict {
                        Button(model.conflict ? "获取最新版本并保留输入" : "重新加载") { Task { await model.load() } }.buttonStyle(MeltedSecondaryButtonStyle()).disabled(model.busy)
                    }
                    if model.dirty && !model.valid { Text("密钥仅允许无空白的 ASCII 字符，最多 4096 字符").foregroundStyle(.secondary).font(.system(size: MeltedType.metadata)) }
                }.padding(MeltedPanelMetrics.inset)
            }
        } footer: {
            HStack {
                Text(model.error ?? (model.dirty ? "有未保存的凭据修改" : "保存仅确认已写入；模型有效性在整理任务中检查"))
                    .font(.system(size: MeltedType.metadata)).foregroundStyle(.secondary)
                Spacer()
                Button { if model.dirty { discard = true } else { dismiss() } } label: { Text("完成").frame(height: MeltedPanelMetrics.controlHeight) }.buttonStyle(MeltedSecondaryButtonStyle()).disabled(model.busy)
                Button { confirming = true } label: { Text(model.section.save.label).frame(height: MeltedPanelMetrics.controlHeight) }.buttonStyle(MeltedPrimaryButtonStyle()).disabled(model.busy || !model.dirty || !model.valid || model.conflict || model.status == nil)
            }
        }
        .frame(width: MeltedPanelMetrics.editorWidth, height: MeltedPanelMetrics.height)
        .task { await model.load() }.onDisappear { model.erase() }
        .interactiveDismissDisabled(model.dirty || model.busy)
        .confirmationDialog(model.section.save.label, isPresented: $confirming) {
            Button(model.section.save.label) { Task { await model.save() } }
            Button("取消", role: .cancel) {}
        } message: { Text(model.section.save.confirmation) }
        .confirmationDialog("放弃未保存的凭据修改？", isPresented: $discard) {
            Button("放弃修改", role: .destructive) { model.erase(); dismiss() }
            Button("继续编辑", role: .cancel) {}
        }
    }
}
