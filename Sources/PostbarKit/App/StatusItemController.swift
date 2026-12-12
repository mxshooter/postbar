import AppKit
import Combine
import SwiftUI

@MainActor
final class StatusItemController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let store: MailStore
    private let settings: AppSettings
    private let auth: AuthSession
    private let actions: PanelActions
    private var cancellables = Set<AnyCancellable>()

    init(store: MailStore, settings: AppSettings, auth: AuthSession, actions: PanelActions) {
        self.store = store
        self.settings = settings
        self.auth = auth
        self.actions = actions
        super.init()

        configureButton()

        let root = PanelView(store: store, settings: settings, auth: auth, actions: actions)
        let hosting = NSHostingController(rootView: root)
        hosting.view.frame = NSRect(
            x: 0,
            y: 0,
            width: PanelMetrics.width,
            height: PanelMetrics.height
        )
        popover.contentViewController = hosting
        popover.contentSize = NSSize(width: PanelMetrics.width, height: PanelMetrics.height)
        popover.behavior = .transient
        popover.animates = true

        bind()
        render()
    }

    func togglePanel() {
        if popover.isShown {
            closePanel()
        } else {
            showPanel()
        }
    }

    func showPanel() {
        guard let button = statusItem.button else { return }
        store.panelWillOpen()
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    func closePanel() {
        popover.performClose(nil)
    }

    private func configureButton() {
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(handleClick)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.imagePosition = .imageLeading
        button.imageHugsTitle = true
    }

    private func bind() {
        store.objectWillChange
            .merge(with: settings.objectWillChange, auth.objectWillChange)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.render()
                }
            }
            .store(in: &cancellables)
    }

    private var menuWatches: [Watch] {
        settings.watches.filter { $0.inMenuBar }
    }

    private var visibleCounts: [(watch: Watch, value: Int)] {
        menuWatches.compactMap { watch in
            guard let value = store.counts[watch.id]?.value else { return nil }
            if settings.hideZeroCounts && value == 0 { return nil }
            return (watch, value)
        }
    }

    private func render() {
        guard let button = statusItem.button else { return }

        let visible = visibleCounts
        let hasUnread = menuWatches.contains { (store.counts[$0.id]?.value ?? 0) > 0 }
        let showsCounts = auth.isSignedIn && settings.menuBarStyle != .iconOnly && !visible.isEmpty

        let title = showsCounts ? menuBarTitle(visible: visible) : NSAttributedString(string: "")
        button.attributedTitle = title

        let needsIcon = (settings.showAppIcon && settings.menuBarStyle != .countsOnly) || title.length == 0
        if needsIcon {
            let useAppIcon = settings.showAppIcon
            let symbol = useAppIcon ? (hasUnread ? "envelope.fill" : "envelope") : "circle.fill"
            let configuration = NSImage.SymbolConfiguration(
                pointSize: useAppIcon ? 12.5 : 5,
                weight: .medium
            )
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Postbar")?
                .withSymbolConfiguration(configuration)
            image?.isTemplate = true
            button.image = image
            button.imagePosition = .imageLeading
        } else {
            button.image = nil
        }

        button.toolTip = tooltip(visible: visible)
        button.setAccessibilityLabel(
            showsCounts
                ? "Postbar \(visible.map { "\($0.watch.title) \($0.value)" }.joined(separator: ", "))"
                : "Postbar"
        )
    }

    private func menuBarTitle(visible: [(watch: Watch, value: Int)]) -> NSAttributedString {
        let title = NSMutableAttributedString()
        let countAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor.labelColor
        ]
        let nameAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 10.5, weight: .regular),
            .foregroundColor: NSColor.labelColor
        ]
        let separatorAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9.5, weight: .regular),
            .foregroundColor: NSColor.tertiaryLabelColor
        ]

        for (index, item) in visible.enumerated() {
            if index > 0 {
                title.append(NSAttributedString(string: " · ", attributes: separatorAttributes))
            }
            if settings.menuBarStyle != .countsOnly, let icon = feedIconAttachment(symbol: item.watch.symbol) {
                title.append(icon)
                title.append(NSAttributedString(string: " ", attributes: nameAttributes))
            }
            if settings.menuBarShowsNames {
                title.append(NSAttributedString(string: "\(item.watch.menuBarTitle) ", attributes: nameAttributes))
            }
            title.append(NSAttributedString(string: CountFormat.menuBar(item.value), attributes: countAttributes))
        }
        return title
    }

    private func feedIconAttachment(symbol: String) -> NSAttributedString? {
        let base = NSImage.SymbolConfiguration(pointSize: 10, weight: .medium)
        let palette = NSImage.SymbolConfiguration(paletteColors: [NSColor.labelColor])
        let config = base.applying(palette)
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
            ?? NSImage(systemSymbolName: "tag", accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        guard let image else { return nil }

        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = CGRect(x: 0, y: -2, width: image.size.width, height: image.size.height)
        return NSAttributedString(attachment: attachment)
    }

    private func tooltip(visible: [(watch: Watch, value: Int)]) -> String {
        var lines = ["Postbar"]
        if auth.isSignedIn {
            if visible.isEmpty {
                lines.append(T("No unread mail", "Нет непрочитанных писем"))
            } else {
                for item in visible {
                    lines.append("\(item.watch.title): \(item.value)")
                }
            }
        } else {
            lines.append(T("Gmail is not connected", "Gmail не подключён"))
        }
        return lines.joined(separator: "\n")
    }

    @objc private func handleClick() {
        let eventType = NSApp.currentEvent?.type
        if eventType == .rightMouseUp || eventType == .rightMouseDown {
            showMenu()
        } else {
            togglePanel()
        }
    }

    private func showMenu() {
        guard let button = statusItem.button else { return }
        let menu = NSMenu()

        menu.addItem(menuItem(T("Refresh", "Обновить"), #selector(refreshFromMenu), "r"))
        menu.addItem(menuItem(T("Open panel", "Открыть панель"), #selector(openFromMenu), ""))
        menu.addItem(.separator())
        menu.addItem(menuItem(T("Settings…", "Настройки…"), #selector(settingsFromMenu), ","))
        if !auth.isSignedIn {
            menu.addItem(menuItem(T("Set up Gmail…", "Настроить Gmail…"), #selector(setupFromMenu), ""))
        }
        menu.addItem(.separator())
        menu.addItem(menuItem(T("Quit Postbar", "Выйти из Postbar"), #selector(quitFromMenu), "q"))

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 5), in: button)
    }

    private func menuItem(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func refreshFromMenu() {
        Task { await store.refresh() }
    }

    @objc private func openFromMenu() {
        showPanel()
    }

    @objc private func settingsFromMenu() {
        actions.openSettings()
    }

    @objc private func setupFromMenu() {
        actions.setUpGmail()
    }

    @objc private func quitFromMenu() {
        actions.quit()
    }
}
