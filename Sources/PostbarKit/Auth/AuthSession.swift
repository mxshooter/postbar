import Foundation

@MainActor
final class AuthSession: ObservableObject {
    enum Status: Equatable {
        case signedOut
        case signingIn
        case signedIn
    }

    @Published private(set) var status: Status = .signedOut
    @Published private(set) var email: String?
    @Published private(set) var hasClient = false
    @Published private(set) var clientID: String?
    @Published private(set) var lastError: String?

    private(set) var tokens: OAuthTokens?
    private(set) var clientConfig: OAuthClientConfig?
    private let oauth = OAuthClient()
    private var signInTask: Task<Void, Never>?
    private var refreshTask: Task<OAuthTokens, Error>?
    private var attempt = 0

    private enum Accounts {
        static let client = "oauth.client"
        static let tokens = "oauth.tokens"
    }

    var isSignedIn: Bool {
        status == .signedIn && tokens != nil
    }

    var isSigningIn: Bool {
        status == .signingIn
    }

    init() {}

    func load() {
        if let data = Keychain.data(account: Accounts.client),
           let config = try? JSONDecoder().decode(OAuthClientConfig.self, from: data) {
            clientConfig = config
            hasClient = config.isConfigured
            clientID = config.clientID
        }

        if let data = Keychain.data(account: Accounts.tokens),
           let stored = try? JSONDecoder().decode(OAuthTokens.self, from: data) {
            if stored.isFresh || stored.refreshToken != nil {
                tokens = stored
                status = .signedIn
            } else {
                Keychain.delete(account: Accounts.tokens)
            }
        }
    }

    func saveClient(_ config: OAuthClientConfig) throws {
        let previousClientID = clientConfig?.clientID
        let data = try JSONEncoder().encode(config)
        try Keychain.set(data, account: Accounts.client)
        clientConfig = config
        hasClient = true
        clientID = config.clientID
        lastError = nil

        if let previousClientID, previousClientID != config.clientID, tokens != nil {
            signOut()
        }
    }

    func signIn() {
        guard !isSigningIn else { return }
        guard let client = clientConfig else {
            lastError = OAuthError.missingClient.localizedDescription
            return
        }

        attempt += 1
        let currentAttempt = attempt
        status = .signingIn
        lastError = nil

        signInTask?.cancel()
        signInTask = Task { [weak self] in
            guard let self else { return }
            do {
                let newTokens = try await self.oauth.authorize(client: client)
                try Task.checkCancellation()
                guard self.attempt == currentAttempt else { return }

                let data = try JSONEncoder().encode(newTokens)
                try Keychain.set(data, account: Accounts.tokens)
                self.tokens = newTokens
                self.status = .signedIn

                if let profile = try? await GmailClient(
                    tokenProvider: { _ in newTokens.accessToken }
                ).profile() {
                    self.email = profile.emailAddress
                }
            } catch is CancellationError {
                self.finishCancelled(attempt: currentAttempt)
            } catch {
                guard self.attempt == currentAttempt else { return }
                self.status = self.tokens == nil ? .signedOut : .signedIn
                self.lastError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    func cancelSignIn() {
        attempt += 1
        signInTask?.cancel()
        signInTask = nil
        if status == .signingIn {
            status = tokens == nil ? .signedOut : .signedIn
        }
    }

    func signOut() {
        attempt += 1
        signInTask?.cancel()
        signInTask = nil
        Keychain.delete(account: Accounts.tokens)
        tokens = nil
        email = nil
        lastError = nil
        status = .signedOut
    }

    func sessionExpired() {
        Keychain.delete(account: Accounts.tokens)
        tokens = nil
        email = nil
        lastError = OAuthError.noRefreshToken.localizedDescription
        status = .signedOut
    }

    func updateEmail(_ value: String?) {
        email = value
    }

    func applyPreview(email: String?, clientID: String?) {
        hasClient = clientID != nil
        self.clientID = clientID
        self.email = email
        tokens = OAuthTokens(
            accessToken: "preview",
            refreshToken: "preview",
            expiresAt: .distantFuture,
            scope: "preview",
            tokenType: "Bearer"
        )
        status = .signedIn
        lastError = nil
    }

    func validAccessToken(forceRefresh: Bool = false) async throws -> String {
        guard let client = clientConfig else { throw OAuthError.missingClient }
        guard let current = tokens else { throw OAuthError.notSignedIn }

        if !forceRefresh, current.isFresh {
            return current.accessToken
        }

        guard let refreshToken = current.refreshToken, !refreshToken.isEmpty else {
            if current.isFresh { return current.accessToken }
            sessionExpired()
            throw OAuthError.noRefreshToken
        }

        if let refreshTask {
            do {
                let refreshed = try await refreshTask.value
                return try applyRefreshed(refreshed)
            } catch let error as OAuthError {
                handleRefreshError(error)
                throw error
            }
        }

        let task = Task { try await oauth.refresh(client: client, refreshToken: refreshToken) }
        refreshTask = task
        do {
            let refreshed = try await task.value
            refreshTask = nil
            return try applyRefreshed(refreshed)
        } catch let error as OAuthError {
            refreshTask = nil
            handleRefreshError(error)
            throw error
        } catch {
            refreshTask = nil
            throw error
        }
    }

    private func applyRefreshed(_ refreshed: OAuthTokens) throws -> String {
        guard var current = tokens else { throw OAuthError.notSignedIn }
        current.accessToken = refreshed.accessToken
        current.expiresAt = refreshed.expiresAt
        current.scope = refreshed.scope ?? current.scope
        current.tokenType = refreshed.tokenType
        if let newRefresh = refreshed.refreshToken { current.refreshToken = newRefresh }

        tokens = current
        if let data = try? JSONEncoder().encode(current) {
            try? Keychain.set(data, account: Accounts.tokens)
        }
        return current.accessToken
    }

    private func handleRefreshError(_ error: OAuthError) {
        if case .tokenExchange(let message) = error, message.lowercased().contains("invalid_grant") {
            sessionExpired()
        }
    }

    private func finishCancelled(attempt: Int) {
        guard self.attempt == attempt else { return }
        status = tokens == nil ? .signedOut : .signedIn
    }
}
