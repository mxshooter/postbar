import Foundation

enum L10n {
    static var override: String?

    static var code: String {
        if let override { return override }
        if let env = ProcessInfo.processInfo.environment["POSTBAR_LANG"], !env.isEmpty {
            return env.hasPrefix("ru") ? "ru" : "en"
        }
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("ru") ? "ru" : "en"
    }

    static var isRussian: Bool { code == "ru" }

    static var locale: Locale {
        Locale(identifier: isRussian ? "ru_RU" : "en_US")
    }

    static func t(_ en: String, _ ru: String) -> String {
        isRussian ? ru : en
    }

    static func relativeTime(_ date: Date, now: Date = Date()) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = locale
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: now)
    }
}

func T(_ en: String, _ ru: String) -> String {
    L10n.t(en, ru)
}

enum TimeFormat {
    static func short(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            let formatter = DateFormatter()
            formatter.locale = L10n.locale
            formatter.dateFormat = "HH:mm"
            return formatter.string(from: date)
        }
        if calendar.isDateInYesterday(date) {
            return T("Yesterday", "Вчера")
        }
        let days = calendar.dateComponents([.day], from: date, to: now).day ?? 0
        let formatter = DateFormatter()
        formatter.locale = L10n.locale
        if days < 7 {
            formatter.dateFormat = "EEE"
        } else if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            formatter.dateFormat = "d MMM"
        } else {
            formatter.dateFormat = "d MMM yy"
        }
        return formatter.string(from: date)
    }
}
