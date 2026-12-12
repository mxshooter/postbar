import Foundation

enum GmailLinks {
    private static func base(email: String?) -> URLComponents {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "mail.google.com"
        components.path = "/mail/u/0/"
        if let email, !email.isEmpty {
            components.queryItems = [URLQueryItem(name: "authuser", value: email)]
        }
        return components
    }

    static func searchURL(email: String?, query: String) -> URL {
        var components = base(email: email)
        components.fragment = "search/\(query)"
        return components.url ?? URL(string: "https://mail.google.com")!
    }

    static func messageURL(email: String?, id: String) -> URL {
        var components = base(email: email)
        components.fragment = "all/\(id)"
        return components.url ?? URL(string: "https://mail.google.com")!
    }

    static func inboxURL(email: String?) -> URL {
        var components = base(email: email)
        components.fragment = "inbox"
        return components.url ?? URL(string: "https://mail.google.com")!
    }

    static func settingsURL() -> URL {
        URL(string: "https://myaccount.google.com/permissions")!
    }
}
