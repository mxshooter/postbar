import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    init(
        store: MailStore,
        settings: AppSettings,
        auth: AuthSession,
        openOnboarding: @escaping () -> Void
    ) {
        let view = SettingsView(
            store: store,
            settings: settings,
            auth: auth,
            openOnboarding: openOnboarding
        )
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = T("Postbar Settings", "Настройки Postbar")
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 720, height: 540))
        window.minSize = NSSize(width: 720, height: 540)
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

@MainActor
final class OnboardingWindowController: NSWindowController {
    init(auth: AuthSession, onDone: @escaping () -> Void) {
        let view = OnboardingView(auth: auth, onDone: onDone)
        let hosting = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: hosting)
        window.title = T("Welcome to Postbar", "Добро пожаловать в Postbar")
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 560, height: 720))
        window.minSize = NSSize(width: 560, height: 620)
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}
