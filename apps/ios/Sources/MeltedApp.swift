// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import MeltedClientState

@main
struct MeltedApp: App {
    @StateObject private var model = WorkspaceModel(platform: .iOS, browserAuthentication: BrowserAuthentication())
    @Environment(\.scenePhase) private var phase
    @AppStorage("appearance") private var appearance = "system"

    var body: some Scene {
        WindowGroup {
            root
                .preferredColorScheme(appearance == "system" ? nil : appearance == "dark" ? .dark : .light)
                .task { await model.bootstrap() }
                .task(id: phase) { await model.setActive(phase == .active) }
        }
    }

    @ViewBuilder private var root: some View {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--component-gallery") {
            ComponentGallery()
        } else {
            WorkspaceView(model: model)
        }
        #else
        WorkspaceView(model: model)
        #endif
    }
}
