import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case account
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return T("General", "Основное")
        case .account: return T("Account", "Аккаунт")
        case .about: return T("About", "О программе")
        }
    }

    var symbol: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .account: return "person.crop.circle"
        case .about: return "info.circle"
        }
    }
}

struct SettingsView: View {
    @ObservedObject var store: MailStore
    @ObservedObject var settings: AppSettings
    @ObservedObject var auth: AuthSession
    let openOnboarding: () -> Void
    var initialTab: SettingsTab? = nil

    @State private var tab: SettingsTab = .general
    @State private var showAddWatch = false
    @State private var dragState = FeedDragState()
    @State private var launchAtLogin = false
    @State private var launchError: String?
    @State private var showSignOutConfirm = false

    init(
        store: MailStore,
        settings: AppSettings,
        auth: AuthSession,
        openOnboarding: @escaping () -> Void,
        initialTab: SettingsTab? = nil
    ) {
        _store = ObservedObject(wrappedValue: store)
        _settings = ObservedObject(wrappedValue: settings)
        _auth = ObservedObject(wrappedValue: auth)
        self.openOnboarding = openOnboarding
        self.initialTab = initialTab
        _tab = State(initialValue: initialTab ?? .general)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider().opacity(0.45)
            content
        }
        .frame(width: 720, height: 600)
        .background(PanelBackground())
        .onAppear {
            launchAtLogin = LaunchAtLogin.isEnabled
        }
        .sheet(isPresented: $showAddWatch) {
            AddWatchSheet(store: store, settings: settings)
        }
        .confirmationDialog(
            T("Sign out of Gmail?", "Отключить Gmail?"),
            isPresented: $showSignOutConfirm
        ) {
            Button(T("Sign out", "Отключить"), role: .destructive) {
                auth.signOut()
            }
            Button(T("Cancel", "Отмена"), role: .cancel) {}
        } message: {
            Text(T(
                "The stored tokens will be deleted from Keychain. You can reconnect at any time.",
                "Сохранённые токены будут удалены из Keychain. Подключиться можно в любой момент."
            ))
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                LogoMark(size: 25)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Postbar")
                        .font(.system(size: 12, weight: .semibold))
                    Text(T("Version \(AppInfo.version)", "Версия \(AppInfo.version)"))
                        .font(.system(size: 8.5))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 14)

            ForEach(SettingsTab.allCases) { item in
                Button {
                    tab = item
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 11, weight: .medium))
                            .frame(width: 15)
                        Text(item.title)
                            .font(.system(size: 11.5, weight: tab == item ? .medium : .regular))
                        Spacer()
                    }
                    .foregroundStyle(tab == item ? Color.primary : Color.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(tab == item ? 0.075 : 0.001))
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 8)
            }

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                Button {
                    NSWorkspace.shared.open(AppInfo.repositoryURL)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                            .font(.system(size: 8.5))
                        Text(T("Source", "Исходники"))
                            .font(.system(size: 9.5))
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                Text("MIT License")
                    .font(.system(size: 8.5))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .padding(.top, 14)
        .frame(width: 168)
        .background(Color.primary.opacity(0.018))
    }

    @ViewBuilder
    private var content: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                switch tab {
                case .general:
                    generalContent
                case .account:
                    accountContent
                case .about:
                    aboutContent
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }

    private var generalContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            pageHeader(
                T("General", "Основное"),
                T("Feeds, menu bar, and refresh.", "Ленты, строка меню и обновление.")
            )

            feedsSection

            SettingsSection(title: T("MENU BAR", "СТРОКА МЕНЮ")) {
                SettingsRow(
                    title: T("Display", "Отображение"),
                    subtitle: T("What sits next to the menu bar icon.", "Что показывать рядом с иконкой в строке меню.")
                ) {
                    Picker("", selection: $settings.menuBarStyle) {
                        ForEach(MenuBarStyle.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 150)
                }
                rowDivider
                SettingsRow(
                    title: T("Show app icon", "Показывать иконку приложения"),
                    subtitle: T("Hide the envelope when the feed icons are enough.", "Скрыть конверт, если хватает иконок лент.")
                ) {
                    Toggle("", isOn: $settings.showAppIcon)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
                rowDivider
                SettingsRow(
                    title: T("Show feed names", "Показывать названия лент"),
                    subtitle: T("For example, “Important 2 · Inbox 12”.", "Например, «Важные 2 · Входящие 12».")
                ) {
                    Toggle("", isOn: $settings.menuBarShowsNames)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
                rowDivider
                SettingsRow(
                    title: T("Hide zero values", "Скрывать нулевые значения"),
                    subtitle: T("Keep the menu bar quiet when nothing is unread.", "Не занимать строку меню, когда непрочитанных нет.")
                ) {
                    Toggle("", isOn: $settings.hideZeroCounts)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }

            SettingsSection(title: T("REFRESH", "ОБНОВЛЕНИЕ")) {
                SettingsRow(
                    title: T("Check Gmail", "Проверять Gmail"),
                    subtitle: T("Each label feed is one lightweight API call; query feeds count matches.", "Каждая лента метки — один лёгкий запрос к API; ленты запросов считают совпадения.")
                ) {
                    Picker("", selection: $settings.refreshInterval) {
                        ForEach(RefreshInterval.allCases) { interval in
                            Text(interval.title).tag(interval)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 150)
                }
                rowDivider
                SettingsRow(
                    title: T("Show recent unread", "Показывать последние письма"),
                    subtitle: T("Sender and subject only, loaded when the panel opens.", "Только отправитель и тема, при открытии панели.")
                ) {
                    Toggle("", isOn: $settings.showRecentMessages)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }

            SettingsSection(title: T("SYSTEM", "СИСТЕМА")) {
                SettingsRow(
                    title: T("Launch at login", "Запускать при входе"),
                    subtitle: T("Start Postbar with your Mac.", "Запускать Postbar вместе с Mac.")
                ) {
                    Toggle("", isOn: Binding(
                        get: { launchAtLogin },
                        set: { newValue in
                            do {
                                try LaunchAtLogin.set(newValue)
                                launchError = nil
                            } catch {
                                launchError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                            }
                            launchAtLogin = LaunchAtLogin.isEnabled
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                }
                rowDivider
                SettingsRow(
                    title: T("Global shortcut", "Глобальная горячая клавиша"),
                    subtitle: T("Open the panel from any app.", "Открывать панель из любого приложения.")
                ) {
                    HStack(spacing: 8) {
                        Text("⌃⌥M")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color.primary.opacity(0.05)))
                        Toggle("", isOn: $settings.hotkeyEnabled)
                            .labelsHidden()
                            .toggleStyle(.switch)
                            .controlSize(.small)
                    }
                }
            }

            if let launchError {
                Text(launchError)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.orange)
            }

            Text(T(
                "Postbar reads feed counts and up to six unread message headers. Message bodies are never stored.",
                "Postbar читает счётчики лент и до шести заголовков непрочитанных писем. Тела писем не сохраняются."
            ))
            .font(.system(size: 9.5))
            .foregroundStyle(.tertiary)
        }
    }

    private var feedsSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                SectionLabel(text: T("FEEDS", "ЛЕНТЫ"))
                Spacer()
                SecondaryButton(title: T("Add feed", "Добавить ленту"), symbol: "plus") {
                    showAddWatch = true
                }
            }

            if settings.watches.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "rectangle.stack")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(.tertiary)
                    Text(T("No feeds yet", "Лент пока нет"))
                        .font(.system(size: 11.5, weight: .medium))
                    Text(T(
                        "Add a Gmail list, label, or search query.",
                        "Добавьте список Gmail, метку или поисковый запрос."
                    ))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    SecondaryButton(title: T("Add feed", "Добавить ленту"), symbol: "plus") {
                        showAddWatch = true
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.primary.opacity(0.025))
                )
            } else {
                VStack(spacing: 0) {
                    ForEach($settings.watches) { $watch in
                        FeedRow(
                            watch: $watch,
                            count: store.counts[watch.id],
                            labels: store.labels,
                            isDefault: watch.id == settings.watches.first?.id,
                            onDragStarted: { dragState.draggedID = watch.id },
                            onMoveUp: { settings.moveWatch(id: watch.id, by: -1) },
                            onMoveDown: { settings.moveWatch(id: watch.id, by: 1) },
                            onDelete: { settings.removeWatch(id: watch.id) }
                        )
                        .onDrop(
                            of: [UTType.text],
                            delegate: FeedDropDelegate(
                                targetID: watch.id,
                                settings: settings,
                                dragState: dragState
                            )
                        )
                        if watch.id != settings.watches.last?.id {
                            rowDivider
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(Color.primary.opacity(0.025))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.055), lineWidth: 0.7)
                )
            }

            Text(T(
                "The Menu bar toggle controls the number in the menu bar; every feed stays in the panel. The first feed is the default, and the list order sets the order of numbers. Drag the handle or use the arrows to reorder. Gmail lists and labels use exact unread metadata; queries stop at 1,000.",
                "Переключатель «В меню» управляет числом в строке меню; все ленты остаются в панели. Первая лента — основная, порядок списка задаёт порядок чисел. Перетаскивайте за ручку или используйте стрелки. Списки и метки используют точные данные Gmail; запросы останавливаются на 1 000."
            ))
            .font(.system(size: 9.5))
            .foregroundStyle(.tertiary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var accountContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            pageHeader(
                T("Account", "Аккаунт"),
                T("The only account Postbar talks to.", "Единственный аккаунт, с которым работает Postbar.")
            )

            SettingsSection(title: T("GMAIL", "GMAIL")) {
                HStack(spacing: 11) {
                    ZStack {
                        Circle().fill(Color.primary.opacity(0.06))
                        Text(initial)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 36, height: 36)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(auth.email ?? (auth.isSignedIn ? T("Gmail account", "Аккаунт Gmail") : T("Not connected", "Не подключено")))
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                        Text(auth.isSignedIn
                            ? T("Connected · read-only access", "Подключено · доступ только для чтения")
                            : T("Sign in to load feeds.", "Войдите, чтобы загрузить ленты."))
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if auth.isSignedIn {
                        SecondaryButton(title: T("Reconnect", "Подключить"), symbol: "arrow.clockwise") {
                            reconnect()
                        }
                        SecondaryButton(title: T("Sign out", "Отключить"), symbol: "rectangle.portrait.and.arrow.right") {
                            showSignOutConfirm = true
                        }
                    } else {
                        SecondaryButton(title: T("Connect Gmail", "Подключить Gmail"), symbol: "person.crop.circle") {
                            openOnboarding()
                        }
                    }
                }
                .padding(11)
            }

            SettingsSection(title: T("OAUTH CLIENT", "OAUTH-КЛИЕНТ")) {
                SettingsRow(
                    title: maskedClientID,
                    subtitle: T(
                        "Your own Google Cloud desktop client. The secret is in Keychain.",
                        "Ваш собственный desktop-клиент Google Cloud. Secret хранится в Keychain."
                    )
                ) {
                    SecondaryButton(title: T("Replace…", "Заменить…"), symbol: "key") {
                        openOnboarding()
                    }
                }
                .help(auth.clientID ?? "")
            }

            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: T("SECURITY", "БЕЗОПАСНОСТЬ"))
                SecurityBullet(
                    symbol: "checkmark.shield",
                    text: T("Only gmail.readonly. Postbar cannot send, delete, or label mail.", "Только gmail.readonly. Postbar не может отправлять, удалять или менять метки.")
                )
                SecurityBullet(
                    symbol: "lock",
                    text: T("Passwords never reach the app. OAuth runs in your default browser with PKCE.", "Пароли не попадают в приложение. OAuth проходит в браузере по умолчанию с PKCE.")
                )
                SecurityBullet(
                    symbol: "key",
                    text: T("Tokens are stored with after-first-unlock, this-device-only protection.", "Токены защищены после первой разблокировки и только на этом устройстве.")
                )
                SecurityBullet(
                    symbol: "network.slash",
                    text: T("No analytics, no third-party servers, no third-party dependencies.", "Без аналитики, сторонних серверов и зависимостей.")
                )
                HStack {
                    LinkButton(title: T("Manage Google access", "Управлять доступом Google")) {
                        NSWorkspace.shared.open(GmailLinks.settingsURL())
                    }
                    Spacer()
                }
                .padding(.top, 2)
            }
        }
    }

    private var aboutContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 14) {
                LogoMark(size: 54)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Postbar")
                        .font(.system(size: 20, weight: .semibold))
                    Text(T("Version \(AppInfo.version) (\(AppInfo.build))", "Версия \(AppInfo.version) (\(AppInfo.build))"))
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
                Spacer()
            }

            Text(T(
                "A small, quiet Gmail companion for the macOS menu bar. Built for exact feed counts, a clean panel, and code you can read in an afternoon.",
                "Небольшой тихий компаньон Gmail для строки меню macOS. Точные счётчики лент, аккуратная панель и код, который можно прочитать за вечер."
            ))
            .font(.system(size: 11.5))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            SettingsSection(title: T("LINKS", "ССЫЛКИ")) {
                linkRow(T("Source repository", "Репозиторий с исходниками"), url: AppInfo.repositoryURL)
                rowDivider
                linkRow(T("Report an issue", "Сообщить о проблеме"), url: AppInfo.issuesURL)
                rowDivider
                linkRow(T("Google OAuth setup guide", "Инструкция по OAuth"), url: AppInfo.oauthGuideURL)
                rowDivider
                linkRow(T("Google account permissions", "Разрешения Google-аккаунта"), url: GmailLinks.settingsURL())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(T("MIT License · © 2026 mxshooter", "Лицензия MIT · © 2026 mxshooter"))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                Text(T(
                    "Inspired by MenuMail and mail-menubar. Not affiliated with Google.",
                    "Вдохновлено MenuMail и mail-menubar. Не связано с Google."
                ))
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func linkRow(_ title: String, url: URL) -> some View {
        Button {
            NSWorkspace.shared.open(url)
        } label: {
            HStack {
                Text(title)
                    .font(.system(size: 11))
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func reconnect() {
        if auth.hasClient {
            auth.signIn()
        } else {
            openOnboarding()
        }
    }

    private var initial: String {
        guard let first = auth.email?.first else { return "?" }
        return String(first).uppercased()
    }

    private var maskedClientID: String {
        guard let id = auth.clientID, !id.isEmpty else {
            return T("Not configured", "Не настроен")
        }
        guard id.count > 34 else { return id }
        return String(id.prefix(18)) + "…" + String(id.suffix(12))
    }

    private func pageHeader(_ title: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
            Text(subtitle)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
        }
    }

    private var rowDivider: some View {
        Divider().opacity(0.45).padding(.leading, 11)
    }
}

private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionLabel(text: title)
            VStack(spacing: 0) {
                content
            }
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.primary.opacity(0.025))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.055), lineWidth: 0.7)
            )
        }
    }
}

private struct SettingsRow<Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
    }
}

private struct FeedRow: View {
    @Binding var watch: Watch
    let count: WatchCount?
    let labels: [GmailLabel]
    let isDefault: Bool
    let onDragStarted: () -> Void
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onDelete: () -> Void

    @State private var contentWidth: CGFloat = 0

    var body: some View {
        HStack(spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.tertiary)
                    .frame(width: 12, height: 22)
                    .help(T("Drag to reorder", "Перетащите, чтобы изменить порядок"))

                Image(systemName: watch.symbol)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 25, height: 25)
                    .background(Circle().fill(Color.primary.opacity(0.05)))

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 5) {
                        Text(watch.title)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                        if isDefault {
                            Text(T("Default", "Основная"))
                                .font(.system(size: 7.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 1)
                                .background(Capsule().fill(Color.primary.opacity(0.055)))
                        }
                        if let value = count?.value {
                            Text("· \(value)")
                                .font(.system(size: 9.5, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.tertiary)
                        }
                    }
                    Text(watch.subtitle(labels: labels))
                        .font(.system(size: 9))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                    if let error = count?.error {
                        Text(error)
                            .font(.system(size: 9))
                            .foregroundStyle(.orange)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 4)
            }
            .background(
                GeometryReader { proxy in
                    Color.clear.preference(key: FeedRowWidthKey.self, value: proxy.size.width)
                }
            )
            .onPreferenceChange(FeedRowWidthKey.self) { contentWidth = $0 }
            .contentShape(Rectangle())
            .onDrag {
                onDragStarted()
                return NSItemProvider(object: watch.id.uuidString as NSString)
            } preview: {
                FeedDragPreview(
                    watch: watch,
                    count: count,
                    labels: labels,
                    isDefault: isDefault,
                    width: contentWidth
                )
            }

            Toggle(T("Menu bar", "В меню"), isOn: $watch.inMenuBar)
                .toggleStyle(.checkbox)
                .controlSize(.small)
                .font(.system(size: 9.5))
                .help(T(
                    "Show this feed in the menu bar.",
                    "Показывать эту ленту в строке меню."
                ))

            HStack(spacing: 1) {
                miniButton("chevron.up", action: onMoveUp)
                miniButton("chevron.down", action: onMoveDown)
            }
            miniButton("trash", action: onDelete)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
    }

    private func miniButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 17, height: 17)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(symbol == "trash" ? T("Remove", "Удалить") : T("Move", "Переместить"))
    }
}

private struct FeedRowWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private final class FeedDragState {
    var draggedID: UUID?
}

private struct FeedDropDelegate: DropDelegate {
    let targetID: UUID
    let settings: AppSettings
    let dragState: FeedDragState

    func validateDrop(info: DropInfo) -> Bool {
        dragState.draggedID != nil
    }

    func dropEntered(info: DropInfo) {
        guard let draggedID = dragState.draggedID, draggedID != targetID else { return }
        settings.moveWatch(id: draggedID, to: targetID)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        dragState.draggedID = nil
        return true
    }
}

private struct FeedDragPreview: View {
    let watch: Watch
    let count: WatchCount?
    let labels: [GmailLabel]
    let isDefault: Bool
    let width: CGFloat

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.tertiary)
                .frame(width: 12, height: 22)

            Image(systemName: watch.symbol)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 25, height: 25)
                .background(Circle().fill(Color.primary.opacity(0.06)))

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text(watch.title)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                    if isDefault {
                        Text(T("Default", "Основная"))
                            .font(.system(size: 7.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.primary.opacity(0.055)))
                    }
                    if let value = count?.value {
                        Text("· \(value)")
                            .font(.system(size: 9.5, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)
                    }
                }
                Text(watch.subtitle(labels: labels))
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                if let error = count?.error {
                    Text(error)
                        .font(.system(size: 9))
                        .foregroundStyle(.orange)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(width: max(width + 20, 300), alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.8)
        )
        .shadow(color: Color.black.opacity(0.18), radius: 8, y: 3)
    }
}

struct AddWatchSheet: View {
    @ObservedObject var store: MailStore
    @ObservedObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var source: WatchSource = .label
    @State private var selectedLabelID = ""
    @State private var query = ""
    @State private var symbol = "tag"
    @State private var inMenuBar = true

    private let symbols = [
        "tag", "tray", "exclamationmark.circle",
        "chevron.left.forwardslash.chevron.right", "star", "bell",
        "person.crop.circle", "envelope"
    ]

    private var selectableLabels: [GmailLabel] {
        let systems = GmailSystemLabel.selectableIDs.compactMap { GmailSystemLabel.descriptor(for: $0) }
        let userLabels = store.labels
            .filter(\.isUserLabel)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return systems + userLabels
    }

    private var selectedLabel: GmailLabel? {
        selectableLabels.first { $0.id == selectedLabelID }
    }

    private var canSave: Bool {
        switch source {
        case .label:
            return selectedLabel != nil
        case .query:
            return !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Text(T("New feed", "Новая лента"))
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                IconButton(symbol: "xmark", help: T("Close", "Закрыть")) {
                    dismiss()
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: T("SOURCE", "ИСТОЧНИК"))
                Picker("", selection: $source) {
                    Text(T("Gmail list or label", "Список или метка Gmail")).tag(WatchSource.label)
                    Text(T("Search query", "Поисковый запрос")).tag(WatchSource.query)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            if source == .label {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(text: T("GMAIL LIST OR LABEL", "СПИСОК ИЛИ МЕТКА"))
                    if selectableLabels.isEmpty {
                        Text(T("No lists available yet. Refresh the panel first.", "Списки ещё не загружены. Сначала обновите панель."))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    } else {
                        Picker("", selection: $selectedLabelID) {
                            ForEach(selectableLabels) { label in
                                Text(GmailSystemLabel.displayName(for: label.id) ?? label.name)
                                    .tag(label.id)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onChange(of: selectedLabelID) { _, newValue in
                            if let label = selectableLabels.first(where: { $0.id == newValue }) {
                                title = GmailSystemLabel.displayName(for: label.id) ?? label.name
                            }
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    SectionLabel(text: T("QUERY", "ЗАПРОС"))
                    TextField("is:unread from:example.com", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 10.5, design: .monospaced))
                    Text(T(
                    "Gmail search syntax. Add is:unread to count only unread mail.",
                    "Синтаксис поиска Gmail. Добавьте is:unread, чтобы считать только непрочитанные."
                ))
                        .font(.system(size: 8.5))
                        .foregroundStyle(.tertiary)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: T("TITLE", "НАЗВАНИЕ"))
                TextField(source == .label ? (selectedLabel?.name ?? T("Feed", "Лента")) : T("Feed", "Лента"), text: $title)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11))
            }

            VStack(alignment: .leading, spacing: 6) {
                SectionLabel(text: T("SYMBOL", "ИКОНКА"))
                HStack(spacing: 7) {
                    ForEach(symbols, id: \.self) { item in
                        Button {
                            symbol = item
                        } label: {
                            Image(systemName: item)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(symbol == item ? Color.primary : Color.secondary)
                                .frame(width: 26, height: 26)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(Color.primary.opacity(symbol == item ? 0.09 : 0.03))
                                )
                                .contentShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            HStack(spacing: 10) {
                Toggle(T("Show in menu bar", "Показывать в строке меню"), isOn: $inMenuBar)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 10.5))
                Spacer()
            }

            HStack {
                Spacer()
                SecondaryButton(title: T("Cancel", "Отмена")) {
                    dismiss()
                }
                PrimaryButton(title: T("Add", "Добавить"), symbol: "plus") {
                    save()
                }
                .frame(width: 110)
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.45)
            }
        }
        .padding(20)
        .frame(width: 430)
        .background(PanelBackground())
        .onAppear {
            guard selectedLabelID.isEmpty else { return }
            let preferred = selectableLabels.first { $0.id == "IMPORTANT" } ?? selectableLabels.first
            if let preferred {
                selectedLabelID = preferred.id
                title = GmailSystemLabel.displayName(for: preferred.id) ?? preferred.name
            }
        }
        .onChange(of: source) { _, newValue in
            guard newValue == .label, let label = selectedLabel else { return }
            title = GmailSystemLabel.displayName(for: label.id) ?? label.name
        }
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        switch source {
        case .label:
            guard let label = selectedLabel else { return }
            settings.addWatch(Watch(
                title: trimmedTitle.isEmpty ? label.name : trimmedTitle,
                source: .label,
                value: label.id,
                labelName: label.name,
                symbol: symbol,
                inMenuBar: inMenuBar
            ))
        case .query:
            let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedQuery.isEmpty else { return }
            settings.addWatch(Watch(
                title: trimmedTitle.isEmpty ? trimmedQuery : trimmedTitle,
                source: .query,
                value: trimmedQuery,
                symbol: symbol,
                inMenuBar: inMenuBar
            ))
        }
        store.watchesChanged()
        dismiss()
    }
}
