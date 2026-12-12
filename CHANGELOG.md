# Changelog

## 1.1.6 — 2026-12-12

- Feed drag preview now keeps the exact point where the row was grabbed. The preview is sized to the row and mirrors its content, instead of using a fixed-width card that made the pointer appear about a quarter into it.
- 31 unit tests.

## 1.1.5 — 2026-12-12

- Fixed the recent unread list showing messages from the previous feed when switching to a feed with zero unread messages. Stale requests are now discarded by generation.
- Feed drag-and-drop now previews the whole feed row and reorders live as it moves over other rows, instead of dragging the handle icon with a copy badge.
- 31 unit tests.

## 1.1.4 — 2026-12-12

- Added a **Show app icon** option; the status item falls back to a small dot when no other content is visible.
- Reduced menu bar spacing between feeds by half.
- Feed order can now be changed by dragging the handle; the arrow buttons remain.
- The recent unread list follows the selected feed and uses that feed's unread query. Feed cards now select a feed instead of opening Gmail; the Gmail link in the footer and message links still open Gmail.
- 31 unit tests.

## 1.1.3 — 2026-12-12

- Feed clicks now open the matching Gmail view: labels open `#label/...`, Important opens `#imp`, Inbox opens `#inbox`, categories open `#category/...`, and queries use encoded search URLs.
- Menu bar numbers show real values instead of capping at `999+`.
- Each menu bar counter shows its feed icon, and feed names use the primary label color for contrast.
- 30 unit tests.

## 1.1.2 — 2026-12-12

- Fixed zero counters: Gmail's `labels.list` does not include `messagesUnread`; Postbar now fetches the exact count with `labels.get` for each watched list or label.
- Feed titles auto-fill from the selected Gmail label and remain editable.
- 26 unit tests.

## 1.1.1 — 2026-12-12

- Fixed paste in the OAuth client fields: added the standard Edit menu with Cmd+X/C/V/A/Z and a Ctrl+V alias.
- Text editing shortcuts now work in every text field, including client ID and client secret.

## 1.1.0 — 2026-12-12

- Feeds replace the old counter model: add any number of feeds for Important, Inbox, Starred, All unread, Sent, Drafts, Spam, Trash, Gmail categories, user labels, or search queries.
- Feed management now lives in **Settings → General**; the separate Counters tab is gone.
- Each feed has its own **Menu bar** checkbox. Every feed stays in the panel, and the first feed is the default.
- First launch creates one feed: Important (unread).
- 25 unit tests, including system-list queries and feed seeding.

## 1.0.0 — 2026-12-12

Initial release.

- Native macOS menu bar app with configurable Gmail label and query counters.
- Default counter: Important (unread).
- Menu bar supports icon + counts, counts only, icon only, optional names, and zero hiding.
- SwiftUI panel with counter cards and six latest unread headers.
- OAuth 2.0 Authorization Code + PKCE with a loopback listener and Keychain storage.
- Read-only `gmail.readonly` scope; no backend, analytics, or third-party dependencies.
- Settings for counters, refresh interval, recent messages, launch at login, and the global shortcut.
- English and Russian interface.
- Fixture-based snapshot renderer, 22 unit tests, and CI.
