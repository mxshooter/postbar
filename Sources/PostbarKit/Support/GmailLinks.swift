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

    static func feedURL(email: String?, watch: Watch, labels: [GmailLabel]) -> URL {
        var components = base(email: email)
        switch watch.source {
        case .query:
            components.percentEncodedFragment = "search/" + encodeSegment(watch.value)
        case .label:
            if let fragment = systemFragment(for: watch.value) {
                components.percentEncodedFragment = fragment
            } else {
                let name = watch.label(in: labels)?.name ?? watch.labelName ?? watch.title
                components.percentEncodedFragment = "label/" + encodeSegment(name)
            }
        }
        return components.url ?? URL(string: "https://mail.google.com")!
    }

    static func searchURL(email: String?, query: String) -> URL {
        var components = base(email: email)
        components.percentEncodedFragment = "search/" + encodeSegment(query)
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

    private static func systemFragment(for id: String) -> String? {
        switch id {
        case "INBOX": return "inbox"
        case "IMPORTANT": return "imp"
        case "STARRED": return "starred"
        case "UNREAD": return "search/" + encodeSegment("is:unread")
        case "SENT": return "sent"
        case "DRAFT": return "drafts"
        case "SPAM": return "spam"
        case "TRASH": return "trash"
        case "CATEGORY_PERSONAL": return "category/personal"
        case "CATEGORY_SOCIAL": return "category/social"
        case "CATEGORY_PROMOTIONS": return "category/promotions"
        case "CATEGORY_UPDATES": return "category/updates"
        case "CATEGORY_FORUMS": return "category/forums"
        default: return nil
        }
    }

    private static func encodeSegment(_ value: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}
