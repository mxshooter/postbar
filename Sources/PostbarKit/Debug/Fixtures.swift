import Foundation

@MainActor
enum Fixtures {
    static let inboxID = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!
    static let importantID = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
    static let projectsID = UUID(uuidString: "33333333-3333-3333-3333-333333333333")!
    static let newslettersID = UUID(uuidString: "44444444-4444-4444-4444-444444444444")!

    static func make(language: String) -> (settings: AppSettings, auth: AuthSession, store: MailStore) {
        L10n.override = language

        let settings = AppSettings(preview: true)
        let labels = [
            GmailLabel(id: "INBOX", name: "INBOX", type: "system", messagesTotal: 1_240, messagesUnread: 12),
            GmailLabel(id: "IMPORTANT", name: "IMPORTANT", type: "system", messagesTotal: 86, messagesUnread: 2),
            GmailLabel(id: "Label_projects", name: "Projects", type: "user", messagesTotal: 212, messagesUnread: 5),
            GmailLabel(id: "Label_newsletters", name: "Newsletters", type: "user", messagesTotal: 88, messagesUnread: 3),
            GmailLabel(id: "Label_receipts", name: "Receipts", type: "user", messagesTotal: 301, messagesUnread: 1)
        ]

        settings.watches = [
            Watch(
                id: importantID,
                title: GmailSystemLabel.displayName(for: "IMPORTANT") ?? "Important",
                source: .label,
                value: "IMPORTANT",
                labelName: "IMPORTANT",
                symbol: "exclamationmark.circle",
                inMenuBar: true
            ),
            Watch(
                id: inboxID,
                title: GmailSystemLabel.displayName(for: "INBOX") ?? "Inbox",
                source: .label,
                value: "INBOX",
                labelName: "INBOX",
                symbol: "tray",
                inMenuBar: false
            ),
            Watch(
                id: projectsID,
                title: "Projects",
                source: .label,
                value: "Label_projects",
                labelName: "Projects",
                symbol: "folder",
                inMenuBar: true
            ),
            Watch(
                id: newslettersID,
                title: "Newsletters",
                source: .label,
                value: "Label_newsletters",
                labelName: "Newsletters",
                symbol: "envelope.open",
                inMenuBar: false
            )
        ]
        settings.refreshInterval = .oneMinute
        settings.menuBarStyle = .iconAndCounts
        settings.menuBarShowsNames = false
        settings.showAppIcon = true
        settings.hideZeroCounts = true
        settings.showRecentMessages = true
        settings.hotkeyEnabled = false

        let auth = AuthSession()
        auth.applyPreview(
            email: "you@gmail.com",
            clientID: "123456789012-abcdefghijklmnopqrstuvwxyz.apps.googleusercontent.com"
        )

        let store = MailStore(auth: auth, settings: settings, preview: true)
        store.applyPreview(
            labels: labels,
            counts: [
                importantID: WatchCount(value: 2),
                inboxID: WatchCount(value: 12),
                projectsID: WatchCount(value: 5),
                newslettersID: WatchCount(value: 3)
            ],
            messages: messages(language: language)
        )
        return (settings, auth, store)
    }

    static func messages(language: String) -> [MailMessage] {
        let now = Date()
        if language == "ru" {
            return [
                MailMessage(id: "m1", senderName: "Анна Смирнова", senderEmail: "anna@example.com", subject: "Ревью макетов к пятнице", date: now.addingTimeInterval(-8 * 60), snippet: ""),
                MailMessage(id: "m2", senderName: "Figma", senderEmail: "notifications@figma.com", subject: "Анна пригласила вас в проект Postbar", date: now.addingTimeInterval(-38 * 60), snippet: ""),
                MailMessage(id: "m3", senderName: "Linear", senderEmail: "no-reply@linear.app", subject: "3 новые задачи в проекте Postbar", date: now.addingTimeInterval(-2 * 3_600), snippet: ""),
                MailMessage(id: "m4", senderName: "Иван Петров", senderEmail: "ivan@example.com", subject: "Счёт за декабрь", date: now.addingTimeInterval(-5 * 3_600), snippet: "")
            ]
        }
        return [
            MailMessage(id: "m1", senderName: "Anna Smith", senderEmail: "anna@example.com", subject: "Design review on Friday", date: now.addingTimeInterval(-8 * 60), snippet: ""),
            MailMessage(id: "m2", senderName: "Figma", senderEmail: "notifications@figma.com", subject: "Anna invited you to Postbar", date: now.addingTimeInterval(-38 * 60), snippet: ""),
            MailMessage(id: "m3", senderName: "Linear", senderEmail: "no-reply@linear.app", subject: "3 new issues in Postbar", date: now.addingTimeInterval(-2 * 3_600), snippet: ""),
            MailMessage(id: "m4", senderName: "Ivan Petrov", senderEmail: "ivan@example.com", subject: "December invoice", date: now.addingTimeInterval(-5 * 3_600), snippet: "")
        ]
    }
}
