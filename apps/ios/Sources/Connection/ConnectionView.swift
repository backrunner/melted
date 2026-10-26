// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedClientState
import MeltedDesignSystem

struct ConnectionView: View {
    @ObservedObject var model: WorkspaceModel
    @State private var operation: Task<Void, Never>?
    @FocusState private var addressFocused: Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            let safeArea = geometry.safeAreaInsets
            let height = geometry.size.height + safeArea.top + safeArea.bottom
            let insets = MeltedConnectionLayout.contentInsets(height: height, safeAreaTop: safeArea.top)
            let top = max(0, insets.top - safeArea.top)
            let bottom = max(0, insets.bottom - safeArea.bottom)
            let viewportHeight = max(0, geometry.size.height - top - bottom)
            MeltedScreen(backdrop: phase == .active, backdropSafeAreaTop: safeArea.top) {
                ScrollView {
                    VStack(alignment: .leading, spacing: MeltedConnection.sectionSpacing) {
                        MeltedWordmark()
                        if model.discovery != nil {
                            ServerConfirmationView(model: model).transition(.opacity)
                        } else {
                            addressForm.transition(.opacity)
                        }
                    }
                    .frame(maxWidth: MeltedConnection.contentMaximum, alignment: .leading)
                    .padding(MeltedMobileLayout.contentInset)
                    .frame(maxWidth: .infinity, minHeight: viewportHeight)
                }
                .scrollDismissesKeyboard(.interactively)
                .accessibilityIdentifier("connection-form")
                // Bind to the keyboard-reduced proposal: the full-screen backdrop must
                // not stretch this viewport back underneath a landscape keyboard.
                .frame(height: viewportHeight)
                // Outside padding bounds the scroll viewport. safeAreaPadding alone lets
                // scrolling fields travel underneath the liquid at the physical screen edge.
                .clipped()
                .padding(.top, top)
                .padding(.bottom, bottom)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: MeltedMotion.transition), value: model.discovery != nil)
        .onDisappear { operation?.cancel() }
    }

    private var addressForm: some View {
        VStack(alignment: .leading, spacing: MeltedConnection.sectionSpacing) {
            Text("连接服务器").meltedFont(.title, weight: .semibold).accessibilityAddTraits(.isHeader)
            MobileField("服务器地址") {
                TextField("https://", text: $model.serverAddress)
                    .textContentType(.URL).keyboardType(.URL)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($addressFocused).submitLabel(.go)
                    .accessibilityIdentifier("server-address")
                    .onSubmit(connect)
            }.disabled(model.connecting)
            if let failure = model.failure { ConnectionFailure(failure: failure) }
            Button(action: connect) {
                MobileActionLabel(title: model.connecting ? "正在连接…" : "连接", busy: model.connecting)
            }
            .buttonStyle(MeltedPrimaryButtonStyle())
            .disabled(model.connecting || model.serverAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("connect-server")
            if model.connecting {
                Button("取消") { operation?.cancel(); model.cancelConnection() }
                    .frame(minHeight: MeltedMobileLayout.minimumTouchTarget)
            }
        }.transaction { $0.animation = nil }
    }

    private func connect() {
        guard !model.connecting else { return }
        addressFocused = false
        operation = Task { await model.discover() }
    }
}

struct MobileField<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    @Environment(\.colorScheme) private var scheme
    init(_ title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: MeltedReading.headingBodySpacing) {
            Text(title).meltedFont(.control, weight: .medium)
            content.meltedFont(.control)
                .padding(MeltedReading.blockInset)
                .frame(minHeight: MeltedMobileLayout.minimumTouchTarget)
                .background(MeltedPalette(scheme).surface, in: RoundedRectangle(cornerRadius: MeltedReading.cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: MeltedReading.cornerRadius).stroke(MeltedPalette(scheme).separator))
                .accessibilityLabel(title)
        }
    }
}

struct MobileActionLabel: View {
    let title: String
    var busy = false
    var body: some View {
        HStack {
            if busy { ProgressView().controlSize(.small) }
            Text(title).meltedFont(.control, weight: .medium)
        }.frame(maxWidth: .infinity, minHeight: MeltedMobileLayout.minimumTouchTarget)
    }
}

struct ConnectionFailure: View {
    let failure: WorkspaceFailure
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(alignment: .leading, spacing: MeltedReading.headingBodySpacing) {
            Label(failure.message, systemImage: "exclamationmark.triangle").meltedFont(.control, weight: .medium)
            Text(failure.guidance).meltedFont(.metadata)
            if let technical = failure.technical {
                DisclosureGroup("错误详情") { Text(technical).textSelection(.enabled) }
                    .meltedFont(.metadata)
            }
        }
        .padding(MeltedNoticeMetrics.inset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MeltedPalette(scheme).surface, in: RoundedRectangle(cornerRadius: MeltedNoticeMetrics.cornerRadius))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("connection-error")
    }
}
