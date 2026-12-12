import Combine
import Foundation

enum RefreshInterval: Int, CaseIterable, Identifiable {
    case thirtySeconds = 30
    case oneMinute = 60
    case twoMinutes = 120
    case fiveMinutes = 300
    case fifteenMinutes = 900

    var id: Int { rawValue }
    var seconds: TimeInterval { TimeInterval(rawValue) }

    var title: String {
        switch self {
        case .thirtySeconds: return T("Every 30 seconds", "Каждые 30 секунд")
        case .oneMinute: return T("Every minute", "Каждую минуту")
        case .twoMinutes: return T("Every 2 minutes", "Каждые 2 минуты")
        case .fiveMinutes: return T("Every 5 minutes", "Каждые 5 минут")
        case .fifteenMinutes: return T("Every 15 minutes", "Каждые 15 минут")
        }
    }
}

enum MenuBarStyle: String, CaseIterable, Identifiable {
    case iconAndCounts
    case countsOnly
    case iconOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .iconAndCounts: return T("Icon + counts", "Иконка + числа")
        case .countsOnly: return T("Counts only", "Только числа")
        case .iconOnly: return T("Icon only", "Только иконка")
        }
    }
}

@MainActor
final class AppSettings: ObservableObject {
    nonisolated static var defaults: UserDefaults {
        UserDefaults(suiteName: "com.mxshooter.postbar") ?? .standard
    }

    @Published var watches: [Watch] {
        didSet { saveWatches() }
    }
    @Published var refreshInterval: RefreshInterval {
        didSet { save(refreshInterval.rawValue, forKey: Keys.refreshInterval) }
    }
    @Published var menuBarStyle: MenuBarStyle {
        didSet { save(menuBarStyle.rawValue, forKey: Keys.menuBarStyle) }
    }
    @Published var menuBarShowsNames: Bool {
        didSet { save(menuBarShowsNames, forKey: Keys.menuBarShowsNames) }
    }
    @Published var showAppIcon: Bool {
        didSet { save(showAppIcon, forKey: Keys.showAppIcon) }
    }
    @Published var hideZeroCounts: Bool {
        didSet { save(hideZeroCounts, forKey: Keys.hideZeroCounts) }
    }
    @Published var showRecentMessages: Bool {
        didSet { save(showRecentMessages, forKey: Keys.showRecentMessages) }
    }
    @Published var hotkeyEnabled: Bool {
        didSet { save(hotkeyEnabled, forKey: Keys.hotkeyEnabled) }
    }
    @Published var hasSeededDefaults: Bool {
        didSet { save(hasSeededDefaults, forKey: Keys.hasSeededDefaults) }
    }

    private let store: UserDefaults
    private let isPreview: Bool

    private enum Keys {
        static let watches = "watches"
        static let refreshInterval = "refreshInterval"
        static let menuBarStyle = "menuBarStyle"
        static let menuBarShowsNames = "menuBarShowsNames"
        static let showAppIcon = "showAppIcon"
        static let hideZeroCounts = "hideZeroCounts"
        static let showRecentMessages = "showRecentMessages"
        static let hotkeyEnabled = "hotkeyEnabled"
        static let hasSeededDefaults = "hasSeededDefaults"
    }

    init(store: UserDefaults = AppSettings.defaults, preview: Bool = false) {
        self.store = store
        self.isPreview = preview

        if !preview,
           let data = store.data(forKey: Keys.watches),
           let decoded = try? JSONDecoder().decode([Watch].self, from: data) {
            watches = decoded
        } else {
            watches = []
        }

        let interval = store.object(forKey: Keys.refreshInterval) as? Int ?? RefreshInterval.oneMinute.rawValue
        refreshInterval = RefreshInterval(rawValue: interval) ?? .oneMinute
        menuBarStyle = MenuBarStyle(rawValue: store.string(forKey: Keys.menuBarStyle) ?? "") ?? .iconAndCounts
        menuBarShowsNames = store.object(forKey: Keys.menuBarShowsNames) as? Bool ?? false
        showAppIcon = store.object(forKey: Keys.showAppIcon) as? Bool ?? true
        hideZeroCounts = store.object(forKey: Keys.hideZeroCounts) as? Bool ?? true
        showRecentMessages = store.object(forKey: Keys.showRecentMessages) as? Bool ?? true
        hotkeyEnabled = store.object(forKey: Keys.hotkeyEnabled) as? Bool ?? false
        hasSeededDefaults = store.object(forKey: Keys.hasSeededDefaults) as? Bool ?? false
    }

    func addWatch(_ watch: Watch) {
        watches.append(watch)
    }

    func removeWatch(id: UUID) {
        watches.removeAll { $0.id == id }
    }

    func moveWatch(from offsets: IndexSet, to destination: Int) {
        watches.move(fromOffsets: offsets, toOffset: destination)
    }

    func moveWatch(id: UUID, by delta: Int) {
        guard let index = watches.firstIndex(where: { $0.id == id }) else { return }
        let target = index + delta
        guard watches.indices.contains(target) else { return }
        watches.swapAt(index, target)
    }

    func moveWatch(id: UUID, to targetID: UUID) {
        guard id != targetID,
              let source = watches.firstIndex(where: { $0.id == id }),
              let target = watches.firstIndex(where: { $0.id == targetID }) else { return }
        let item = watches.remove(at: source)
        watches.insert(item, at: min(target, watches.count))
    }

    func updateLabelNames(from labels: [GmailLabel]) {
        var changed = false
        var updated = watches
        for index in updated.indices where updated[index].source == .label {
            if let label = labels.first(where: { $0.id == updated[index].value }),
               updated[index].labelName != label.name {
                updated[index].labelName = label.name
                changed = true
            }
        }
        if changed { watches = updated }
    }

    func seedDefaultWatches(labels: [GmailLabel]) {
        guard !hasSeededDefaults else { return }
        guard watches.isEmpty else {
            hasSeededDefaults = true
            return
        }

        let defaultLabel = labels.first(where: { $0.id == "IMPORTANT" })
            ?? labels.first(where: { $0.id == "INBOX" })
        guard let defaultLabel else { return }

        hasSeededDefaults = true
        watches = [
            Watch(
                title: GmailSystemLabel.displayName(for: defaultLabel.id) ?? "Important",
                source: .label,
                value: defaultLabel.id,
                labelName: defaultLabel.name,
                symbol: defaultLabel.id == "IMPORTANT" ? "exclamationmark.circle" : "tray",
                inMenuBar: true
            )
        ]
    }

    private func save<T>(_ value: T, forKey key: String) {
        guard !isPreview else { return }
        store.set(value, forKey: key)
    }

    private func saveWatches() {
        guard !isPreview else { return }
        guard let data = try? JSONEncoder().encode(watches) else { return }
        store.set(data, forKey: Keys.watches)
    }
}
