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
    @Published private(set) var selectedFeedID: UUID?
    @Published private(set) var lastRefresh: Date?
    @Published private(set) var lastMessagesRefresh: Date?
    @Published private(set) var isRefreshing = false
    @Published private(set) var isRefreshingMessages = false
    @Published private(set) var lastError: String?

    private let auth: AuthSession
    private let settings: AppSettings
    private let labelsCacheKey = "postbar.cachedLabels"
    private var lastMessagesQuery: String?
    private var messagesGeneration = 0
    private var activeMessageLoads = 0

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

    var selectedWatch: Watch? {
        settings.watches.first { $0.id == selectedFeedID }
    }

    func selectFeed(id: UUID) {
        guard settings.watches.contains(where: { $0.id == id }) else { return }
        guard selectedFeedID != id else { return }
        selectedFeedID = id
        resetMessagesForSelection()
        if settings.showRecentMessages {
            Task { await loadRecentMessages(force: true) }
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
            if ensureSelectedFeed() {
                resetMessagesForSelection()
            }

            var results: [UUID: WatchCount] = [:]
            var labelCounts: [String: WatchCount] = [:]

            for watch in settings.watches {
                switch watch.source {
                case .label:
                    if let cached = labelCounts[watch.value] {
                        results[watch.id] = cached
                        continue
                    }
                    let count = try await resolveLabelCount(for: watch, labels: fetchedLabels)
                    labelCounts[watch.value] = count
                    results[watch.id] = count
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

    private func resolveLabelCount(for watch: Watch, labels: [GmailLabel]) async throws -> WatchCount {
        do {
            let label = try await gmail.label(id: watch.value)
            if let unread = label.messagesUnread {
                return WatchCount(value: unread)
            }
            return try await queryCount(for: watch, labels: labels)
        } catch {
            if case GmailError.unauthorized = error { throw error }
            if GmailSystemLabel.query(for: watch.value) != nil {
                return try await queryCount(for: watch, labels: labels)
            }
            return WatchCount(value: nil, error: friendly(error))
        }
    }

    private func queryCount(for watch: Watch, labels: [GmailLabel]) async throws -> WatchCount {
        do {
            let result = try await gmail.countMessages(query: watch.searchQuery(labels: labels))
            return WatchCount(value: result.count, isApproximate: result.approximate)
        } catch {
            if case GmailError.unauthorized = error { throw error }
            return WatchCount(value: nil, error: friendly(error))
        }
    }

    func refreshIfNeeded(minAge: TimeInterval) async {
        if let lastRefresh, Date().timeIntervalSince(lastRefresh) < minAge {
            return
        }
        await refresh()
    }

    func loadRecentMessages(force: Bool = false) async {
        guard auth.isSignedIn, settings.showRecentMessages else { return }
        if ensureSelectedFeed() {
            resetMessagesForSelection()
        }
        guard let feed = selectedWatch else {
            messages = []
            lastMessagesRefresh = Date()
            lastMessagesQuery = nil
            return
        }

        let generation = messagesGeneration
        let query = unreadQuery(for: feed)
        if !force, lastMessagesQuery == query,
           let lastMessagesRefresh, Date().timeIntervalSince(lastMessagesRefresh) < 45 {
            return
        }

        activeMessageLoads += 1
        isRefreshingMessages = true
        defer {
            activeMessageLoads -= 1
            if activeMessageLoads == 0 {
                isRefreshingMessages = false
            }
        }

        do {
            let page = try await gmail.listMessages(query: query, maxResults: 6)
            guard generation == messagesGeneration, selectedFeedID == feed.id else { return }
            let references = page.messages ?? []
            if references.isEmpty {
                messages = []
                lastMessagesQuery = query
                lastMessagesRefresh = Date()
                return
            }

            var loaded: [MailMessage] = []
            for reference in references {
                if let detail = try? await gmail.message(id: reference.id) {
                    loaded.append(MailMessage.make(from: detail))
                }
            }
            guard generation == messagesGeneration, selectedFeedID == feed.id else { return }
            messages = loaded
            lastMessagesQuery = query
            lastMessagesRefresh = Date()
        } catch {
            if case GmailError.unauthorized = error {
                auth.sessionExpired()
                clear()
            } else if generation == messagesGeneration {
                lastMessagesRefresh = Date()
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
        counts = counts.filter { ids.contains($0.key) }

        let selectionChanged = ensureSelectedFeed()
        if selectionChanged {
            resetMessagesForSelection()
        }

        let needsCounts = settings.watches.contains { counts[$0.id] == nil }
        if needsCounts, auth.isSignedIn {
            Task { await refresh() }
        }
        if selectionChanged, settings.showRecentMessages, auth.isSignedIn {
            Task { await loadRecentMessages(force: true) }
        }
    }

    func clear() {
        counts = [:]
        labels = []
        messages = []
        messagesGeneration += 1
        selectedFeedID = nil
        lastRefresh = nil
        lastMessagesRefresh = nil
        lastMessagesQuery = nil
        lastError = nil
        AppSettings.defaults.removeObject(forKey: labelsCacheKey)
    }

    func applyPreview(labels: [GmailLabel], counts: [UUID: WatchCount], messages: [MailMessage]) {
        self.labels = labels
        self.counts = counts
        self.messages = messages
        messagesGeneration += 1
        selectedFeedID = settings.watches.first?.id
        if let first = settings.watches.first {
            lastMessagesQuery = unreadQuery(for: first)
        }
        lastRefresh = Date().addingTimeInterval(-40)
        lastMessagesRefresh = Date()
    }

    @discardableResult
    private func ensureSelectedFeed() -> Bool {
        if let selectedFeedID, settings.watches.contains(where: { $0.id == selectedFeedID }) {
            return false
        }
        selectedFeedID = settings.watches.first?.id
        return true
    }

    private func resetMessagesForSelection() {
        messagesGeneration += 1
        messages = []
        lastMessagesRefresh = nil
        lastMessagesQuery = nil
    }

    private func unreadQuery(for feed: Watch) -> String {
        let base = feed.searchQuery(labels: labels)
        if base.range(of: "is:unread", options: .caseInsensitive) != nil {
            return base
        }
        return base + " is:unread"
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
