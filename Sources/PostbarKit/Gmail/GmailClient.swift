import Foundation

@MainActor
struct GmailClient {
    typealias TokenProvider = @MainActor (Bool) async throws -> String

    private let tokenProvider: TokenProvider
    private let session: URLSession

    init(tokenProvider: @escaping TokenProvider) {
        self.tokenProvider = tokenProvider
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 30
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    func profile() async throws -> GmailProfile {
        try await decode(path: "profile")
    }

    func labels() async throws -> [GmailLabel] {
        let response: GmailLabelsResponse = try await decode(path: "labels")
        return response.labels ?? []
    }

    func label(id: String) async throws -> GmailLabel {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let safeID = id.addingPercentEncoding(withAllowedCharacters: allowed) ?? id
        return try await decode(path: "labels/\(safeID)")
    }

    func listMessages(query: String, maxResults: Int = 6, pageToken: String? = nil) async throws -> GmailMessageList {
        var items = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "maxResults", value: String(maxResults))
        ]
        if let pageToken {
            items.append(URLQueryItem(name: "pageToken", value: pageToken))
        }
        return try await decode(path: "messages", query: items)
    }

    func message(id: String) async throws -> GmailMessageDetail {
        try await decode(path: "messages/\(id)", query: [
            URLQueryItem(name: "format", value: "metadata"),
            URLQueryItem(name: "metadataHeaders", value: "From"),
            URLQueryItem(name: "metadataHeaders", value: "Subject"),
            URLQueryItem(name: "metadataHeaders", value: "Date")
        ])
    }

    func countMessages(query: String, cap: Int = 1_000) async throws -> (count: Int, approximate: Bool) {
        var total = 0
        var pageToken: String?
        var pages = 0

        repeat {
            let page = try await listMessages(query: query, maxResults: 500, pageToken: pageToken)
            total += page.messages?.count ?? 0
            pageToken = page.nextPageToken
            pages += 1
        } while pageToken != nil && total < cap && pages < 4

        return (total, pageToken != nil)
    }

    private func decode<T: Decodable>(path: String, query: [URLQueryItem] = []) async throws -> T {
        let data = try await request(path: path, query: query)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw GmailError.decoding(error.localizedDescription)
        }
    }

    private func request(path: String, query: [URLQueryItem]) async throws -> Data {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "gmail.googleapis.com"
        components.path = "/gmail/v1/users/me/" + path
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let url = components.url else {
            throw GmailError.transport("Invalid URL")
        }

        func perform(_ token: String) async throws -> (Data, HTTPURLResponse) {
            var request = URLRequest(url: url)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw GmailError.transport("No HTTP response")
                }
                return (data, http)
            } catch let error as GmailError {
                throw error
            } catch {
                throw GmailError.transport(error.localizedDescription)
            }
        }

        var (data, http) = try await perform(try await tokenProvider(false))
        if http.statusCode == 401 {
            let fresh = try await tokenProvider(true)
            (data, http) = try await perform(fresh)
        }

        guard (200..<300).contains(http.statusCode) else {
            if http.statusCode == 401 {
                throw GmailError.unauthorized
            }
            let message = (try? JSONDecoder().decode(GmailErrorResponse.self, from: data))?.error.message
                ?? HTTPURLResponse.localizedString(forStatusCode: http.statusCode)
            throw GmailError.http(http.statusCode, message)
        }
        return data
    }
}
