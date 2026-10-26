// SPDX-FileCopyrightText: 2026 Melted contributors
// SPDX-License-Identifier: GPL-3.0-or-later
import AuthenticationServices
import UIKit
import MeltedClientState

@MainActor
final class BrowserAuthentication: NSObject, BrowserAuthenticating, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?
    private var continuation: CheckedContinuation<URL, any Error>?
    private var anchor: UIWindow?
    private var generation = UUID()

    func authenticate(_ url: URL) async throws -> URL {
        guard session == nil,
              let window = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive })?.windows.first(where: \.isKeyWindow)
        else { throw CancellationError() }
        let request = UUID(); generation = request
        anchor = window
        return try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                self.continuation = continuation
                let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "melted") { [weak self] callback, error in
                    Task { @MainActor in
                        guard self?.generation == request else { return }
                        if let callback { self?.finish(.success(callback)) }
                        else if (error as? ASWebAuthenticationSessionError)?.code == .canceledLogin { self?.finish(.failure(CancellationError())) }
                        else { self?.finish(.failure(error ?? CancellationError())) }
                    }
                }
                session.presentationContextProvider = self
                self.session = session
                if !session.start() { finish(.failure(CancellationError())) }
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                guard self?.generation == request else { return }
                self?.cancel()
            }
        }
    }

    func cancel() {
        session?.cancel()
        finish(.failure(CancellationError()))
    }

    private func finish(_ result: Result<URL, any Error>) {
        generation = UUID()
        let pending = continuation
        continuation = nil; session = nil; anchor = nil
        pending?.resume(with: result)
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        // authenticate refuses to start without a live scene window.
        anchor ?? UIWindow()
    }
}
