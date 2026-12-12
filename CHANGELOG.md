# Changelog

## 1.0.0 — 2026-12-12

Initial release.

- Native macOS menu bar app with configurable Gmail label and query counters.
- Default counters: Important (unread) and the `github` label, when present.
- Menu bar supports icon + counts, counts only, icon only, optional names, and zero hiding.
- SwiftUI panel with counter cards and six latest unread headers.
- OAuth 2.0 Authorization Code + PKCE with a loopback listener and Keychain storage.
- Read-only `gmail.readonly` scope; no backend, analytics, or third-party dependencies.
- Settings for counters, refresh interval, recent messages, launch at login, and the global shortcut.
- English and Russian interface.
- Fixture-based snapshot renderer, 22 unit tests, and CI.
