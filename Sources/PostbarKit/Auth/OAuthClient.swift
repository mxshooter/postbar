import AppKit
import Foundation

@MainActor
final class OAuthClient {
    private let session: URLSession
    private let authEndpoint = URL(string: "https://accounts.google.com/o/oauth2/v2/auth")!
    private let tokenEndpoint = URL(string: "https://oauth2.googleapis.com/token")!
    private let scope = "https://www.googleapis.com/auth/gmail.readonly"

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 60
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    func authorize(client: OAuthClientConfig) async throws -> OAuthTokens {
        let verifier = PKCE.randomURLSafe()
        let challenge = PKCE.challenge(for: verifier)
        let state = PKCE.randomURLSafe(byteCount: 24)

        let server = try LoopbackServer(expectedState: state)
        let port = try await server.start()
        defer { server.stop() }
        let redirectURI = "http://127.0.0.1:\(port)"

        var components = URLComponents(url: authEndpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: client.clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent")
        ]
        guard let url = components.url else {
            throw OAuthError.authorization("Cannot build the authorization URL")
        }

        NSWorkspace.shared.open(url)
        let query = try await withTaskCancellationHandler {
            try await server.waitForCallback()
        } onCancel: {
            server.stop()
        }

        guard query["state"] == state else { throw OAuthError.stateMismatch }
        if let error = query["error"] {
            throw OAuthError.authorization(query["error_description"] ?? error)
        }
        guard let code = query["code"] else {
            throw OAuthError.authorization("No authorization code")
        }

        return try await exchange(client: client, code: code, verifier: verifier, redirectURI: redirectURI)
    }

    func refresh(client: OAuthClientConfig, refreshToken: String) async throws -> OAuthTokens {
        let data = try await postForm([
            "client_id": client.clientID,
            "client_secret": client.clientSecret,
            "refresh_token": refreshToken,
            "grant_type": "refresh_token"
        ])
        return try tokens(from: data)
    }

    private func exchange(
        client: OAuthClientConfig,
        code: String,
        verifier: String,
        redirectURI: String
    ) async throws -> OAuthTokens {
        let data = try await postForm([
            "client_id": client.clientID,
            "client_secret": client.clientSecret,
            "code": code,
            "code_verifier": verifier,
            "redirect_uri": redirectURI,
            "grant_type": "authorization_code"
        ])
        return try tokens(from: data)
    }

    private func tokens(from data: Data) throws -> OAuthTokens {
        let response: GoogleTokenResponse
        do {
            response = try JSONDecoder().decode(GoogleTokenResponse.self, from: data)
        } catch {
            throw OAuthError.tokenExchange(T("Google returned an unexpected token response.", "Google вернул неожиданный ответ с токеном."))
        }
        return OAuthTokens(
            accessToken: response.access_token,
            refreshToken: response.refresh_token,
            expiresAt: Date().addingTimeInterval(TimeInterval(response.expires_in)),
            scope: response.scope,
            tokenType: response.token_type ?? "Bearer"
        )
    }

    private func postForm(_ parameters: [String: String]) async throws -> Data {
        var request = URLRequest(url: tokenEndpoint)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = Data(formEncode(parameters).utf8)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw OAuthError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            if let googleError = try? JSONDecoder().decode(GoogleOAuthErrorResponse.self, from: data) {
                let code = googleError.error ?? "error"
                let description = googleError.error_description
                throw OAuthError.tokenExchange(description.map { "\(code): \($0)" } ?? code)
            }
            throw OAuthError.tokenExchange("HTTP \(status)")
        }
        return data
    }

    private func formEncode(_ parameters: [String: String]) -> String {
        parameters
            .map { "\(percentEncode($0.key))=\(percentEncode($0.value))" }
            .sorted()
            .joined(separator: "&")
    }

    private func percentEncode(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
