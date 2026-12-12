import Combine
import Foundation

struct WatchCount: Equatable {
    var value: Int?
    var isApproximate: Bool = false
    var error: String?

    var isEmpty: Bool {
        value == nil && error == nil
    }
}

@MainActor
final class MailStore: ObservableObject {
    @Published private(set) var counts: [UUID: WatchCount] = [:]
    @Published private(set) var labels: [GmailLabel] = []
    @Published private(set) var messages: [MailMessage] = []
    @Published private(set) var lastRefresh: Date?
    @Published private(set) var lastMessagesRefresh: Date?
    @Published private(set) var isRefreshing = false
    @Published private(set) var isRefreshingMessages = false
    @Published private(set) var lastError: String?

    private let auth: AuthSession
    private let settings: AppSettings
    private let labelsCacheKey = "postbar.cachedLabels"

    private var gmail: GmailClient {
        GmailClient { [auth] force in
            try await auth.validAccessToken(forceRefresh: force)
        }
    }

    init(auth: AuthSession, settings: AppSettings, preview: Bool = false) {
        self.auth = auth
        self.settings = settings
        if !preview {
            loadCachedLabels()
        }
    }

    func bootstrap() async {
        guard auth.isSignedIn else { return }
        await refresh()
        if settings.showRecentMessages {
            await loadRecentMessages(force: true)
        }
    }

    func handleAuthChange(isSignedIn: Bool) {
        if isSignedIn {
            Task { await bootstrap() }
        } else {
            clear()
        }
    }

    func refresh() async {
        guard auth.isSignedIn, !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let fetchedLabels = try await gmail.labels()
            labels = fetchedLabels
            saveCachedLabels()

            settings.updateLabelNames(from: fetchedLabels)
            settings.seedDefaultWatches(labels: fetchedLabels)

            var results: [UUID: WatchCount] = [:]
            for watch in settings.watches {
                switch watch.source {
                case .label:
                    if let label = fetchedLabels.first(where: { $0.id == watch.value }) {
                        results[watch.id] = WatchCount(value: label.messagesUnread ?? 0)
                    } else if GmailSystemLabel.query(for: watch.value) != nil {
                        do {
                            let result = try await gmail.countMessages(
                                query: watch.searchQuery(labels: fetchedLabels)
                            )
                            results[watch.id] = WatchCount(
                                value: result.count,
                                isApproximate: result.approximate
                            )
                        } catch {
                            if case GmailError.unauthorized = error { throw error }
                            results[watch.id] = WatchCount(value: nil, error: friendly(error))
                        }
                    } else {
                        results[watch.id] = WatchCount(
                            value: nil,
                            error: T("Label not found in this account.", "Метка не найдена в этом аккаунте.")
                        )
                    }
                case .query:
                    do {
                        let result = try await gmail.countMessages(query: watch.value)
                        results[watch.id] = WatchCount(value: result.count, isApproximate: result.approximate)
                    } catch {
                        if case GmailError.unauthorized = error { throw error }
                        results[watch.id] = WatchCount(value: nil, error: friendly(error))
                    }
                }
            }

            counts = results
            lastRefresh = Date()
            lastError = nil

            if auth.email == nil {
                if let profile = try? await gmail.profile() {
                    auth.updateEmail(profile.emailAddress)
                }
            }
        } catch {
            handleFailure(error)
        }
    }

    func refreshIfNeeded(minAge: TimeInterval) async {
        if let lastRefresh, Date().timeIntervalSince(lastRefresh) < minAge {
            return
        }
        await refresh()
    }

    func loadRecentMessages(force: Bool = false) async {
        guard auth.isSignedIn, settings.showRecentMessages, !isRefreshingMessages else { return }
        if !force, let lastMessagesRefresh, Date().timeIntervalSince(lastMessagesRefresh) < 45 {
            return
        }

        isRefreshingMessages = true
        defer { isRefreshingMessages = false }

        do {
            let page = try await gmail.listMessages(query: "in:inbox is:unread", maxResults: 6)
            let references = page.messages ?? []
            if references.isEmpty {
                messages = []
                lastMessagesRefresh = Date()
                return
            }

            var loaded: [MailMessage] = []
            for reference in references {
                if let detail = try? await gmail.message(id: reference.id) {
                    loaded.append(MailMessage.make(from: detail))
                }
            }
            messages = loaded
            lastMessagesRefresh = Date()
        } catch {
            if case GmailError.unauthorized = error {
                auth.sessionExpired()
                clear()
            }
        }
    }

    func panelWillOpen() {
        Task {
            await refreshIfNeeded(minAge: 15)
            await loadRecentMessages(force: false)
        }
    }

    func watchesChanged() {
        let ids = Set(settings.watches.map(\.id))
        var results = counts.filter { ids.contains($0.key) }
        var needsQuery = false

        for watch in settings.watches {
            switch watch.source {
            case .label:
                if let label = labels.first(where: { $0.id == watch.value }) {
                    results[watch.id] = WatchCount(value: label.messagesUnread ?? 0)
                } else if GmailSystemLabel.query(for: watch.value) != nil {
                    needsQuery = true
                } else if results[watch.id] == nil {
                    results[watch.id] = WatchCount(value: nil)
                }
            case .query:
                if results[watch.id] == nil { needsQuery = true }
            }
        }

        counts = results
        if needsQuery, auth.isSignedIn {
            Task { await refresh() }
        }
    }

    func clear() {
        counts = [:]
        labels = []
        messages = []
        lastRefresh = nil
        lastMessagesRefresh = nil
        lastError = nil
        AppSettings.defaults.removeObject(forKey: labelsCacheKey)
    }

    func applyPreview(labels: [GmailLabel], counts: [UUID: WatchCount], messages: [MailMessage]) {
        self.labels = labels
        self.counts = counts
        self.messages = messages
        lastRefresh = Date().addingTimeInterval(-40)
        lastMessagesRefresh = Date()
    }

    private func handleFailure(_ error: Error) {
        if case GmailError.unauthorized = error {
            auth.sessionExpired()
            clear()
            return
        }
        if let oauth = error as? OAuthError, oauth == .noRefreshToken || oauth == .notSignedIn {
            auth.sessionExpired()
            clear()
            return
        }
        lastError = friendly(error)
    }

    private func friendly(_ error: Error) -> String {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            return description
        }
        return error.localizedDescription
    }

    private func loadCachedLabels() {
        guard let data = AppSettings.defaults.data(forKey: labelsCacheKey),
              let decoded = try? JSONDecoder().decode([GmailLabel].self, from: data) else {
            return
        }
        labels = decoded
    }

    private func saveCachedLabels() {
        guard let data = try? JSONEncoder().encode(labels) else { return }
        AppSettings.defaults.set(data, forKey: labelsCacheKey)
    }
}
