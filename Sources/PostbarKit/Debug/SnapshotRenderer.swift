import AppKit
import SwiftUI

@MainActor
enum SnapshotRenderer {
    static func run(outputDirectory: URL) {
        let fileManager = FileManager.default
        try? fileManager.createDirectory(at: outputDirectory, withIntermediateDirectories: true)

        for language in ["ru", "en"] {
            L10n.override = language
            let fixture = Fixtures.make(language: language)

            for scheme in [ColorScheme.light, ColorScheme.dark] {
                apply(scheme)
                let name = scheme == .dark ? "dark" : "light"
                render(
                    PanelView(
                        store: fixture.store,
                        settings: fixture.settings,
                        auth: fixture.auth,
                        actions: .none
                    )
                    .environment(\.colorScheme, scheme),
                    width: PanelMetrics.width,
                    height: PanelMetrics.height,
                    to: outputDirectory.appendingPathComponent("panel-\(language)-\(name).png")
                )
            }

            apply(.light)
            render(
                SettingsView(
                    store: fixture.store,
                    settings: fixture.settings,
                    auth: fixture.auth,
                    openOnboarding: {},
                    initialTab: .general
                )
                .environment(\.colorScheme, .light),
                width: 720,
                height: 540,
                to: outputDirectory.appendingPathComponent("settings-general-\(language)-light.png")
            )

            render(
                SettingsView(
                    store: fixture.store,
                    settings: fixture.settings,
                    auth: fixture.auth,
                    openOnboarding: {},
                    initialTab: .watches
                )
                .environment(\.colorScheme, .light),
                width: 720,
                height: 540,
                to: outputDirectory.appendingPathComponent("settings-watches-\(language)-light.png")
            )

            render(
                SettingsView(
                    store: fixture.store,
                    settings: fixture.settings,
                    auth: fixture.auth,
                    openOnboarding: {},
                    initialTab: .account
                )
                .environment(\.colorScheme, .light),
                width: 720,
                height: 540,
                to: outputDirectory.appendingPathComponent("settings-account-\(language)-light.png")
            )

            if language == "ru" {
                apply(.dark)
                render(
                    SettingsView(
                        store: fixture.store,
                        settings: fixture.settings,
                        auth: fixture.auth,
                        openOnboarding: {},
                        initialTab: .watches
                    )
                    .environment(\.colorScheme, .dark),
                    width: 720,
                    height: 540,
                    to: outputDirectory.appendingPathComponent("settings-watches-ru-dark.png")
                )
            }

            apply(.light)
            render(
                OnboardingView(auth: AuthSession(), onDone: {})
                    .environment(\.colorScheme, .light),
                width: 560,
                height: 720,
                to: outputDirectory.appendingPathComponent("onboarding-\(language)-light.png")
            )

            if language == "ru" {
                apply(.dark)
                render(
                    OnboardingView(auth: AuthSession(), onDone: {})
                        .environment(\.colorScheme, .dark),
                    width: 560,
                    height: 720,
                    to: outputDirectory.appendingPathComponent("onboarding-ru-dark.png")
                )
            }
        }

        apply(.light)
        print("Snapshots written to \(outputDirectory.path)")
    }

    private static func apply(_ scheme: ColorScheme) {
        NSApp.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
    }

    private static func render<V: View>(
        _ view: V,
        width: CGFloat,
        height: CGFloat,
        to url: URL
    ) {
        let content = view
            .frame(width: width, height: height)
            .background(Color(nsColor: .windowBackgroundColor))

        let hosting = NSHostingView(rootView: content)
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.wantsLayer = true

        let window = NSWindow(
            contentRect: hosting.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.appearance = NSApp.appearance
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
        window.orderFrontRegardless()

        hosting.layoutSubtreeIfNeeded()
        window.displayIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.15))
        hosting.layoutSubtreeIfNeeded()

        guard let representation = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: Int(width * 2),
            pixelsHigh: Int(height * 2),
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            print("Could not allocate bitmap for \(url.lastPathComponent)")
            window.orderOut(nil)
            return
        }
        representation.size = NSSize(width: width, height: height)
        hosting.cacheDisplay(in: hosting.bounds, to: representation)

        guard let data = representation.representation(using: .png, properties: [:]) else {
            print("Could not encode \(url.lastPathComponent)")
            window.orderOut(nil)
            return
        }
        do {
            try data.write(to: url)
            print("Wrote \(url.lastPathComponent)")
        } catch {
            print("Could not write \(url.lastPathComponent): \(error.localizedDescription)")
        }
        window.orderOut(nil)
    }
}
