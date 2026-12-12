import Foundation

struct OAuthClientConfig: Codable, Equatable {
    var clientID: String
    var clientSecret: String

    var isConfigured: Bool {
        !clientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !clientSecret.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var maskedID: String {
        guard clientID.count > 24 else { return clientID }
        return String(clientID.prefix(16)) + "…" + String(clientID.suffix(9))
    }

    static func validate(clientID: String, clientSecret: String) throws -> OAuthClientConfig {
        let id = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = clientSecret.trimmingCharacters(in: .whitespacesAndNewlines)
        guard id.count > 20, id.hasSuffix(".apps.googleusercontent.com") else {
            throw OAuthError.invalidClient(T("Client ID must end with .apps.googleusercontent.com.", "Client ID должен заканчиваться на .apps.googleusercontent.com."))
        }
        guard !secret.isEmpty else {
            throw OAuthError.invalidClient(T("Client secret is empty.", "Client secret пустой."))
        }
        return OAuthClientConfig(clientID: id, clientSecret: secret)
    }
}

struct OAuthTokens: Codable, Equatable {
    var accessToken: String
    var refreshToken: String?
    var expiresAt: Date
    var scope: String?
    var tokenType: String

    var isFresh: Bool {
        expiresAt > Date().addingTimeInterval(45)
    }
}

struct GoogleTokenResponse: Decodable {
    let access_token: String
    let expires_in: Int
    let refresh_token: String?
    let scope: String?
    let token_type: String?
}

struct GoogleOAuthErrorResponse: Decodable {
    let error: String?
    let error_description: String?
}

struct GoogleClientFile: Decodable {
    struct Details: Decodable {
        let client_id: String
        let client_secret: String?
    }

    let installed: Details?
    let web: Details?

    static func parse(_ data: Data) throws -> OAuthClientConfig {
        let file: GoogleClientFile
        do {
            file = try JSONDecoder().decode(GoogleClientFile.self, from: data)
        } catch {
            throw OAuthError.invalidClient(T("This is not a Google OAuth client JSON file.", "Это не JSON-файл OAuth-клиента Google."))
        }
        if let installed = file.installed, let secret = installed.client_secret {
            return try OAuthClientConfig.validate(clientID: installed.client_id, clientSecret: secret)
        }
        if file.web != nil {
            throw OAuthError.invalidClient(T("Create a client of type “Desktop app”, not “Web application”.", "Создайте клиент типа «Desktop app», а не «Web application»."))
        }
        throw OAuthError.invalidClient(T("The file has no installed OAuth client.", "В файле нет OAuth-клиента типа installed."))
    }
}

enum OAuthError: LocalizedError, Equatable {
    case missingClient
    case invalidClient(String)
    case notSignedIn
    case noRefreshToken
    case cancelled
    case timeout
    case stateMismatch
    case authorization(String)
    case tokenExchange(String)
    case network(String)

    var errorDescription: String? {
        switch self {
        case .missingClient:
            return T("Add a Google OAuth client first.", "Сначала добавьте OAuth-клиент Google.")
        case .invalidClient(let message):
            return message
        case .notSignedIn:
            return T("Sign in to Gmail first.", "Сначала войдите в Gmail.")
        case .noRefreshToken:
            return T("The session ended. Sign in again.", "Сессия завершилась. Войдите снова.")
        case .cancelled:
            return T("Sign-in cancelled.", "Вход отменён.")
        case .timeout:
            return T("Sign-in timed out. Try again.", "Время входа истекло. Попробуйте снова.")
        case .stateMismatch:
            return T("The sign-in response did not match the request.", "Ответ на вход не совпал с запросом.")
        case .authorization(let message):
            return T("Google sign-in failed: \(message)", "Вход через Google не удался: \(message)")
        case .tokenExchange(let message):
            return T("Token exchange failed: \(message)", "Обмен токена не удался: \(message)")
        case .network(let message):
            return T("Network error: \(message)", "Ошибка сети: \(message)")
        }
    }
}
