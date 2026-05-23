import Foundation
import SwiftUI
@preconcurrency import GoogleSignIn

@MainActor
@Observable
final class GoogleAuth {
    enum AuthError: LocalizedError {
        case notConfigured
        case noPresenter
        case noUser
        case underlying(Error)

        var errorDescription: String? {
            switch self {
            case .notConfigured:
                return "Google OAuth isn't configured yet — set googleClientID in Config.swift and the reversed URL scheme in Info.plist."
            case .noPresenter:
                return "Couldn't find a window to present the Google sign-in sheet."
            case .noUser:
                return "Sign-in returned no user."
            case .underlying(let e):
                return e.localizedDescription
            }
        }
    }

    struct CurrentUser: Equatable {
        var email: String
        var displayName: String?
        var givenName: String?
        var photoURL: URL?
    }

    private(set) var currentUser: CurrentUser?
    private(set) var lastError: String?

    init() {
        configure()
    }

    /// Configure GIDSignIn on launch. Idempotent.
    private func configure() {
        guard Config.isGoogleConfigured else { return }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: Config.googleClientID)
    }

    /// Restore a previous session if the user signed in before.
    func restorePreviousSignInIfAvailable() async {
        guard Config.isGoogleConfigured else { return }
        do {
            let user = try await GIDSignIn.sharedInstance.restorePreviousSignIn()
            apply(user)
        } catch {
            // No previous session — that's fine.
            currentUser = nil
        }
    }

    /// Present the Google sign-in flow and request the Gmail scopes.
    func signIn() async throws {
        guard Config.isGoogleConfigured else {
            lastError = AuthError.notConfigured.errorDescription
            throw AuthError.notConfigured
        }
        guard let presenter = Self.topViewController() else {
            throw AuthError.noPresenter
        }

        do {
            let result = try await GIDSignIn.sharedInstance.signIn(
                withPresenting: presenter,
                hint: nil,
                additionalScopes: Config.gmailScopes
            )
            apply(result.user)
        } catch {
            lastError = error.localizedDescription
            throw AuthError.underlying(error)
        }
    }

    func signOut() {
        GIDSignIn.sharedInstance.signOut()
        currentUser = nil
    }

    /// Returns a fresh access token, refreshing automatically when expired.
    func freshAccessToken() async throws -> String {
        guard Config.isGoogleConfigured else { throw AuthError.notConfigured }
        guard let user = GIDSignIn.sharedInstance.currentUser else { throw AuthError.noUser }
        let refreshed = try await user.refreshTokensIfNeeded()
        return refreshed.accessToken.tokenString
    }

    /// The set of scopes the user has actually granted (may be narrower than asked).
    func grantedScopes() -> [String] {
        GIDSignIn.sharedInstance.currentUser?.grantedScopes ?? []
    }

    var hasGmailReadScope: Bool {
        grantedScopes().contains("https://www.googleapis.com/auth/gmail.readonly")
    }
    var hasGmailComposeScope: Bool {
        grantedScopes().contains("https://www.googleapis.com/auth/gmail.compose")
    }

    private func apply(_ user: GIDGoogleUser) {
        let profile = user.profile
        currentUser = CurrentUser(
            email: profile?.email ?? "",
            displayName: profile?.name,
            givenName: profile?.givenName,
            photoURL: profile?.imageURL(withDimension: 120)
        )
    }

    /// Best-effort traversal to find the foreground window's top view controller.
    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes
        let windowScene = scenes
            .compactMap { $0 as? UIWindowScene }
            .first(where: { $0.activationState == .foregroundActive })
            ?? scenes.compactMap { $0 as? UIWindowScene }.first
        guard let root = windowScene?.windows.first(where: { $0.isKeyWindow })?.rootViewController
                ?? windowScene?.windows.first?.rootViewController
        else { return nil }
        return topMost(root)
    }

    private static func topMost(_ vc: UIViewController) -> UIViewController {
        if let presented = vc.presentedViewController { return topMost(presented) }
        if let nav = vc as? UINavigationController, let top = nav.topViewController { return topMost(top) }
        if let tab = vc as? UITabBarController, let sel = tab.selectedViewController { return topMost(sel) }
        return vc
    }
}

extension GIDGoogleUser {
    /// Wraps the SDK's callback-style refresh in an async function.
    func refreshTokensIfNeeded() async throws -> GIDGoogleUser {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<GIDGoogleUser, Error>) in
            self.refreshTokensIfNeeded { user, error in
                if let error { cont.resume(throwing: error); return }
                cont.resume(returning: user ?? self)
            }
        }
    }
}
