import AppKit
import SwiftUI

struct PanelActions {
    var refresh: () -> Void = {}
    var openSettings: () -> Void = {}
    var setUpGmail: () -> Void = {}
    var openURL: (URL) -> Void = { _ in }
    var quit: () -> Void = {}

    static let none = PanelActions()
}

struct PanelView: View {
    @ObservedObject var store: MailStore
    @ObservedObject var settings: AppSettings
    @ObservedObject var auth: AuthSession
    let actions: PanelActions

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.45)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    if auth.isSignedIn {
                        if let error = store.lastError {
                            errorBanner(error)
                        }
                        watchedCards
                        if settings.showRecentMessages, !panelWatches.isEmpty {
                            messagesSection
                        }
                    } else {
                        connectCard
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
            }
            Divider().opacity(0.45)
            footer
        }
        .frame(width: PanelMetrics.width, height: PanelMetrics.height)
        .background(PanelBackground())
    }

    private var header: some View {
        HStack(spacing: 9) {
            LogoMark(size: 27)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text("Postbar")
                        .font(.system(size: 12.5, weight: .semibold))
                    StatusDot(kind: statusKind)
                }
                Text(auth.email ?? (auth.isSignedIn ? "Gmail" : T("Not connected", "Не подключено")))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            IconButton(
                symbol: "arrow.clockwise",
                help: T("Refresh", "Обновить"),
                isBusy: store.isRefreshing,
                action: actions.refresh
            )
            IconButton(
                symbol: "gearshape",
                help: T("Settings", "Настройки"),
                action: actions.openSettings
            )
        }
        .padding(.horizontal, 13)
        .padding(.top, 11)
        .padding(.bottom, 9)
    }

    private var statusKind: StatusDot.Kind {
        if !auth.isSignedIn { return .idle }
        return store.lastError == nil ? .ok : .warning
    }

    private var panelWatches: [Watch] {
        settings.watches
    }

    private var gridColumns: [GridItem] {
        panelWatches.count == 1
            ? [GridItem(.flexible(), spacing: 10)]
            : [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
    }

    @ViewBuilder
    private var watchedCards: some View {
        if panelWatches.isEmpty {
            if store.isRefreshing {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(T("Loading feeds…", "Загружаю ленты…"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 24)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "number")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(.tertiary)
                    Text(T("No feeds yet", "Лент пока нет"))
                        .font(.system(size: 11.5, weight: .medium))
                    Text(T(
                        "Add a Gmail list, label, or query in Settings.",
                        "Добавьте список, метку или запрос Gmail в настройках."
                    ))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    SecondaryButton(title: T("Open settings", "Открыть настройки"), symbol: "gearshape") {
                        actions.openSettings()
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
            }
        } else {
            LazyVGrid(columns: gridColumns, spacing: 10) {
                ForEach(panelWatches) { watch in
                    WatchCard(
                        watch: watch,
                        count: store.counts[watch.id],
                        isSelected: (store.selectedFeedID ?? panelWatches.first?.id) == watch.id
                    ) {
                        store.selectFeed(id: watch.id)
                    }
                }
            }
        }
    }

    private var messagesSection: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                SectionLabel(text: T("UNREAD", "НЕПРОЧИТАННЫЕ"))
                Spacer()
                Text(store.selectedWatch?.title ?? "")
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                if store.isRefreshingMessages {
                    ProgressView().controlSize(.mini)
                }
            }
            .padding(.top, 2)

            if store.messages.isEmpty {
                if store.lastMessagesRefresh == nil {
                    HStack(spacing: 7) {
                        ProgressView().controlSize(.mini)
                        Text(T("Loading messages…", "Загружаю письма…"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 18)
                } else {
                    emptyUnread
                }
            } else {
                VStack(spacing: 1) {
                    ForEach(store.messages.prefix(6)) { message in
                        MessageRow(message: message) {
                            actions.openURL(GmailLinks.messageURL(email: auth.email, id: message.id))
                        }
                    }
                }
            }
        }
    }

    private var emptyUnread: some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(.tertiary)
            Text(T("No unread mail", "Нет непрочитанных писем"))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 20)
    }

    private func errorBanner(_ error: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 10))
                .foregroundStyle(.orange)
                .padding(.top, 1)
            Text(error)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(T("Retry", "Повторить"), action: actions.refresh)
                .buttonStyle(.plain)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.orange.opacity(0.09)))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.16), lineWidth: 0.7)
        )
    }

    private var connectCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            VStack(alignment: .leading, spacing: 5) {
                Text(T("Gmail, without the tab", "Gmail без вкладки"))
                    .font(.system(size: 17, weight: .semibold))
                Text(T(
                    "Your own menu bar feed: important mail and any Gmail list, label, or query.",
                    "Своя лента в строке меню: важные письма и любой список, метка или запрос Gmail."
                ))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 7) {
                SecurityBullet(symbol: "lock", text: T("No password. Google sign-in with OAuth 2.0 + PKCE.", "Без пароля. Вход через Google по OAuth 2.0 + PKCE."))
                SecurityBullet(symbol: "eye.slash", text: T("Read-only Gmail access. The app cannot send or delete.", "Доступ к Gmail только для чтения. Приложение не может отправлять или удалять."))
                SecurityBullet(symbol: "key", text: T("Tokens stay in the macOS Keychain.", "Токены хранятся в macOS Keychain."))
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.primary.opacity(0.035))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.055), lineWidth: 0.7)
            )

            PrimaryButton(title: T("Set up Gmail", "Настроить Gmail"), symbol: "arrow.right", action: actions.setUpGmail)

            if let error = auth.lastError {
                Text(error)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 2)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            LinkButton(title: "Gmail", symbol: "arrow.up.right") {
                actions.openURL(GmailLinks.inboxURL(email: auth.email))
            }
            Spacer()
            if let last = store.lastRefresh {
                Text("\(T("Updated", "Обновлено")) \(L10n.relativeTime(last))")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }
            IconButton(symbol: "power", help: T("Quit Postbar", "Выйти из Postbar"), action: actions.quit)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 7)
    }
}

private struct WatchCard: View {
    let watch: Watch
    let count: WatchCount?
    let isSelected: Bool
    let select: () -> Void

    @State private var hover = false

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Image(systemName: watch.symbol)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 23, height: 23)
                        .background(Circle().fill(Color.primary.opacity(0.06)))
                    Spacer(minLength: 0)
                    if count?.isApproximate == true {
                        Text("≈")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.tertiary)
                    } else if count?.error != nil {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 8))
                            .foregroundStyle(.orange)
                    }
                }

                Spacer(minLength: 5)

                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    Text(CountFormat.card(count?.value))
                        .font(.system(size: 23, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(count?.value == 0 ? Color.secondary : Color.primary)
                        .contentTransition(.numericText())
                }

                Text(watch.title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(11)
            .frame(maxWidth: .infinity, minHeight: 86, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(isSelected ? 0.095 : hover ? 0.075 : 0.042))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(
                        Color.primary.opacity(isSelected ? 0.18 : hover ? 0.10 : 0.055),
                        lineWidth: isSelected ? 1.1 : 0.7
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help(
            count?.error ?? T(
                "Show recent unread from this feed",
                "Показать последние непрочитанные из этой ленты"
            )
        )
    }
}

private struct MessageRow: View {
    let message: MailMessage
    let action: () -> Void

    @State private var hover = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                ZStack {
                    Circle().fill(Color.primary.opacity(0.06))
                    Text(message.initial)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(width: 25, height: 25)

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(message.senderName)
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        Text(TimeFormat.short(message.date))
                            .font(.system(size: 9))
                            .foregroundStyle(.tertiary)
                            .fixedSize()
                    }
                    Text(message.subject)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(hover ? 0.045 : 0.001))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
