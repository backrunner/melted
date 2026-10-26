// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Testing
import Foundation
import MeltedClientState
import MeltedDesignSystem
@testable import Melted

@Test @MainActor func desktopShellUsesSharedStateAndNativeBrowserAdapter() throws {
    let suite = "melted-shell-test-\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = WorkspaceModel(defaults: defaults, platform: .macOS, browserAuthentication: BrowserAuthentication())
    // Construct every top-level shell against the extracted model, without Keychain or network IO.
    _ = WorkspaceView(model: model)
    _ = SettingsView(model: model)
    #expect(model.platform.localIdentityTitle == "仅此 Mac")
    #expect(MeltedType.reading == 16)
    #expect(MeltedType.control == 13)
}
