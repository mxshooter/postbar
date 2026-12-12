import Foundation

enum WatchSource: String, Codable, CaseIterable, Identifiable {
    case label
    case query

    var id: String { rawValue }
}

struct Watch: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var source: WatchSource
    var value: String
    var labelName: String?
    var symbol: String
    var inMenuBar: Bool

    init(
        id: UUID = UUID(),
        title: String,
        source: WatchSource,
        value: String,
        labelName: String? = nil,
        symbol: String = "tag",
        inMenuBar: Bool = true
    ) {
        self.id = id
        self.title = title
        self.source = source
        self.value = value
        self.labelName = labelName
        self.symbol = symbol
        self.inMenuBar = inMenuBar
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, source, value, labelName, symbol, inMenuBar
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try container.decode(String.self, forKey: .title)
        source = try container.decodeIfPresent(WatchSource.self, forKey: .source) ?? .label
        value = try container.decode(String.self, forKey: .value)
        labelName = try container.decodeIfPresent(String.self, forKey: .labelName)
        symbol = try container.decodeIfPresent(String.self, forKey: .symbol) ?? "tag"
        inMenuBar = try container.decodeIfPresent(Bool.self, forKey: .inMenuBar) ?? true
    }

    func label(in labels: [GmailLabel]) -> GmailLabel? {
        guard source == .label else { return nil }
        return labels.first { $0.id == value }
    }

    func searchBase(labels: [GmailLabel]) -> String {
        switch source {
        case .query:
            return value
        case .label:
            if let system = GmailSystemLabel.query(for: value) {
                return system
            }
            let name = label(in: labels)?.name ?? labelName ?? title
            return "label:\"\(name)\""
        }
    }

    func searchQuery(labels: [GmailLabel]) -> String {
        let base = searchBase(labels: labels)
        switch source {
        case .query:
            return base
        case .label:
            return base == "is:unread" ? base : base + " is:unread"
        }
    }

    func subtitle(labels: [GmailLabel]) -> String {
        switch source {
        case .label:
            if let systemName = GmailSystemLabel.displayName(for: value) {
                return T("Gmail list · \(systemName)", "Список Gmail · \(systemName)")
            }
            let name = label(in: labels)?.name ?? labelName ?? value
            return T("Label · \(name)", "Метка · \(name)")
        case .query:
            return T("Query · \(value)", "Запрос · \(value)")
        }
    }

    var menuBarTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 14 else { return trimmed }
        return String(trimmed.prefix(13)) + "…"
    }
}

enum GmailSystemLabel {
    static let selectableIDs = [
        "INBOX",
        "IMPORTANT",
        "STARRED",
        "UNREAD",
        "SENT",
        "DRAFT",
        "SPAM",
        "TRASH",
        "CATEGORY_PERSONAL",
        "CATEGORY_SOCIAL",
        "CATEGORY_PROMOTIONS",
        "CATEGORY_UPDATES",
        "CATEGORY_FORUMS"
    ]

    static func displayName(for id: String) -> String? {
        switch id {
        case "INBOX": return T("Inbox", "Входящие")
        case "IMPORTANT": return T("Important", "Важные")
        case "STARRED": return T("Starred", "Избранные")
        case "SENT": return T("Sent", "Отправленные")
        case "DRAFT": return T("Drafts", "Черновики")
        case "SPAM": return T("Spam", "Спам")
        case "TRASH": return T("Trash", "Корзина")
        case "UNREAD": return T("All unread", "Все непрочитанные")
        case "CATEGORY_PERSONAL": return T("Personal", "Личное")
        case "CATEGORY_SOCIAL": return T("Social", "Соцсети")
        case "CATEGORY_PROMOTIONS": return T("Promotions", "Промоакции")
        case "CATEGORY_UPDATES": return T("Updates", "Обновления")
        case "CATEGORY_FORUMS": return T("Forums", "Форумы")
        default: return nil
        }
    }

    static func query(for id: String) -> String? {
        switch id {
        case "INBOX": return "in:inbox"
        case "IMPORTANT": return "is:important"
        case "STARRED": return "is:starred"
        case "SENT": return "in:sent"
        case "DRAFT": return "in:drafts"
        case "SPAM": return "in:spam"
        case "TRASH": return "in:trash"
        case "UNREAD": return "is:unread"
        case "CATEGORY_PERSONAL": return "category:personal"
        case "CATEGORY_SOCIAL": return "category:social"
        case "CATEGORY_PROMOTIONS": return "category:promotions"
        case "CATEGORY_UPDATES": return "category:updates"
        case "CATEGORY_FORUMS": return "category:forums"
        default: return nil
        }
    }

    static func descriptor(for id: String) -> GmailLabel? {
        guard let name = displayName(for: id) else { return nil }
        return GmailLabel(id: id, name: name, type: "system")
    }

    static func isSelectable(_ label: GmailLabel) -> Bool {
        if label.isUserLabel { return true }
        return selectableIDs.contains(label.id)
    }
}
