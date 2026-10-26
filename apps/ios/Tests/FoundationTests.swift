// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation
import Testing
import MeltedClientState
import MeltedDesignSystem
import MeltedRendering

@Test @MainActor func mobileFoundationUsesSharedStateAndMobileTypography() throws {
    let suite = "melted-ios-test-\(UUID())"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }
    let model = WorkspaceModel(defaults: defaults, platform: .iOS)
    #expect(model.serverAddress.isEmpty)
    #expect(model.platform.localIdentityTitle == "仅此 iPhone")
    #expect(MeltedType.reading == 17)
    #expect(MeltedMobileLayout.minimumTouchTarget == 44)
    #expect(SafeLinks.url("javascript:alert(1)") == nil)
}
