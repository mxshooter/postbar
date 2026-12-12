import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = AppSettings()
    private let auth = AuthSession()
    private lazy var store = MailStore(auth: auth, settings: settings)

    private var statusController: StatusItemController?
    private var settingsWindow: SettingsWindowController?
    private var onboardingWindow: OnboardingWindowController?
    private var timer: Timer?
    private var hotKey: GlobalHotKey?
    private var cancellables = Set<AnyCancellable>()
    private var wakeObserver: NSObjectProtocol?
    private var controlVPasteMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if handleSnapshotArguments() { return }

        configureMainMenu()
        installControlVPasteAlias()
        auth.load()
        _ = store

        let actions = PanelActions(
            refresh: { [weak self] in
                guard let self else { return }
                Task {
                    await self.store.refresh()
                    await self.store.loadRecentMessages(force: false)
                }
            },
            openSettings: { [weak self] in
                self?.statusController?.closePanel()
                self?.showSettings()
            },
            setUpGmail: { [weak self] in
                self?.statusController?.closePanel()
                self?.showOnboarding()
            },
            openURL: { [weak self] url in
                self?.statusController?.closePanel()
                NSWorkspace.shared.open(url)
            },
            quit: {
                NSApp.terminate(nil)
            }
        )

        statusController = StatusItemController(
            store: store,
            settings: settings,
            auth: auth,
            actions: actions
        )

        bind()
        startTimer()
        configureHotKey()
        observeWake()

        if !auth.hasClient {
            showOnboardingOnFirstLaunch()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
        if let controlVPasteMonitor {
            NSEvent.removeMonitor(controlVPasteMonitor)
        }
    }

    private func bind() {
        auth.$status
            .removeDuplicates()
            .sink { [weak self] status in
                Task { @MainActor in
                    self?.store.handleAuthChange(isSignedIn: status == .signedIn)
                }
            }
            .store(in: &cancellables)

        settings.$watches
            .dropFirst()
            .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.store.watchesChanged()
                }
            }
            .store(in: &cancellables)

        settings.$refreshInterval
            .dropFirst()
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.startTimer()
                }
            }
            .store(in: &cancellables)

        settings.$hotkeyEnabled
            .dropFirst()
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.configureHotKey()
                }
            }
            .store(in: &cancellables)
    }

    private func configureMainMenu() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()

        let about = NSMenuItem(
            title: T("About Postbar", "О Postbar"),
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        about.target = NSApp
        appMenu.addItem(about)
        appMenu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: T("Settings…", "Настройки…"),
            action: #selector(openSettingsFromMenu),
            keyEquivalent: ","
        )
        settingsItem.target = self
        appMenu.addItem(settingsItem)
        appMenu.addItem(.separator())

        let quit = NSMenuItem(
            title: T("Quit Postbar", "Выйти из Postbar"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quit.target = NSApp
        appMenu.addItem(quit)

        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        let editItem = NSMenuItem(title: T("Edit", "Правка"), action: nil, keyEquivalent: "")
        let editMenu = NSMenu(title: T("Edit", "Правка"))
        editMenu.addItem(withTitle: T("Undo", "Отменить"), action: Selector(("undo:")), keyEquivalent: "z")
        let redo = NSMenuItem(
            title: T("Redo", "Повторить"),
            action: Selector(("redo:")),
            keyEquivalent: "z"
        )
        redo.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redo)
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: T("Cut", "Вырезать"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: T("Copy", "Копировать"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: T("Paste", "Вставить"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: T("Select All", "Выбрать всё"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        NSApp.mainMenu = mainMenu
    }

    private func installControlVPasteAlias() {
        controlVPasteMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let flags = event.modifierFlags
            let isVKey = event.keyCode == UInt16(kVK_ANSI_V)
                || event.charactersIgnoringModifiers?.lowercased() == "v"
            guard flags.contains(.control),
                  !flags.contains(.command),
                  !flags.contains(.option),
                  isVKey else {
                return event
            }
            if NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil) {
                return nil
            }
            return event
        }
    }

    @objc private func openSettingsFromMenu() {
        showSettings()
    }

    private func startTimer() {
        timer?.invalidate()
        let interval = settings.refreshInterval.seconds
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.store.refresh()
            }
        }
        timer.tolerance = min(15, interval * 0.1)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func configureHotKey() {
        hotKey = nil
        guard settings.hotkeyEnabled else { return }
        hotKey = GlobalHotKey.controlOptionM { [weak self] in
            Task { @MainActor in
                self?.statusController?.togglePanel()
            }
        }
    }

    private func observeWake() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.store.refresh()
            }
        }
    }

    private func showOnboardingOnFirstLaunch() {
        let key = "didShowWelcome"
        guard !AppSettings.defaults.bool(forKey: key) else { return }
        AppSettings.defaults.set(true, forKey: key)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.showOnboarding()
        }
    }

    private func showSettings() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController(
                store: store,
                settings: settings,
                auth: auth,
                openOnboarding: { [weak self] in
                    self?.showOnboarding()
                }
            )
        }
        settingsWindow?.show()
    }

    private func showOnboarding() {
        if onboardingWindow == nil {
            onboardingWindow = OnboardingWindowController(auth: auth) { [weak self] in
                self?.onboardingWindow?.close()
                self?.statusController?.showPanel()
            }
        }
        onboardingWindow?.show()
    }

    private func handleSnapshotArguments() -> Bool {
        let arguments = CommandLine.arguments
        guard let index = arguments.firstIndex(of: "--snapshot") else { return false }
        let path = arguments.indices.contains(index + 1) ? arguments[index + 1] : "docs/screenshots"
        SnapshotRenderer.run(outputDirectory: URL(fileURLWithPath: path))
        NSApp.terminate(nil)
        return true
    }
}
