// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The shell owns AuthenticationServices presentation; state owns the PKCE exchange.
@MainActor
public protocol BrowserAuthenticating: AnyObject {
    func authenticate(_ url: URL) async throws -> URL
    func cancel()
}

public enum WorkspacePlatform: Sendable {
    case macOS, iOS

    public static var current: Self {
        #if os(macOS)
        .macOS
        #else
        .iOS
        #endif
    }

    public var initialServerAddress: String { self == .macOS ? "http://127.0.0.1:8421" : "" }
    public var localIdentityTitle: String { self == .macOS ? "仅此 Mac" : "仅此 iPhone" }
    public var addressGuidance: String {
        self == .macOS ? "使用 HTTPS 地址；本机可用 http://127.0.0.1:8421" : "使用这台 iPhone 可以访问的 HTTPS 服务器地址"
    }
}
