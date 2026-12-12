import Foundation

struct GmailProfile: Decodable, Equatable {
    let emailAddress: String
    let messagesTotal: Int?
    let threadsTotal: Int?
    let historyId: String?
}

struct GmailLabel: Codable, Identifiable, Equatable, Hashable {
    let id: String
    var name: String
    var type: String?
    var messagesTotal: Int?
    var messagesUnread: Int?
    var labelListVisibility: String?
    var messageListVisibility: String?

    var isUserLabel: Bool { type == "user" }

    init(
        id: String,
        name: String,
        type: String? = nil,
        messagesTotal: Int? = nil,
        messagesUnread: Int? = nil,
        labelListVisibility: String? = nil,
        messageListVisibility: String? = nil
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.messagesTotal = messagesTotal
        self.messagesUnread = messagesUnread
        self.labelListVisibility = labelListVisibility
        self.messageListVisibility = messageListVisibility
    }
}

struct GmailLabelsResponse: Decodable {
    let labels: [GmailLabel]?
}

struct GmailMessageRef: Decodable, Equatable {
    let id: String
    let threadId: String?
}

struct GmailMessageList: Decodable {
    let messages: [GmailMessageRef]?
    let nextPageToken: String?
    let resultSizeEstimate: Int?
}

struct GmailMessageDetail: Decodable {
    struct Payload: Decodable {
        struct Header: Decodable {
            let name: String
            let value: String
        }

        let headers: [Header]?
    }

    let id: String
    let threadId: String?
    let labelIds: [String]?
    let snippet: String?
    let internalDate: String?
    let payload: Payload?

    func header(_ name: String) -> String? {
        payload?.headers?.first { $0.name.caseInsensitiveCompare(name) == .orderedSame }?.value
    }
}

struct GmailErrorResponse: Decodable {
    struct Details: Decodable {
        let code: Int?
        let message: String?
        let status: String?
    }

    let error: Details
}

enum GmailError: Error, LocalizedError, Equatable {
    case unauthorized
    case http(Int, String)
    case transport(String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .unauthorized:
            return T("Session expired. Sign in again.", "Сессия истекла. Войдите снова.")
        case .http(let code, let message):
            if code == 403 {
                return T("Google refused the request: \(message)", "Google отклонил запрос: \(message)")
            }
            return T("Google error \(code): \(message)", "Ошибка Google \(code): \(message)")
        case .transport(let message):
            return T("Network error: \(message)", "Ошибка сети: \(message)")
        case .decoding(let message):
            return T("Unexpected response: \(message)", "Неожиданный ответ: \(message)")
        }
    }
}
