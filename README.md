# Postbar

**Gmail feeds in your macOS menu bar. Read-only. No password. No backend.**

Postbar is a small native menu bar app that answers one question at a glance: *how much unread mail actually matters right now?* It shows separate counts for the Gmail feeds you choose — Important, Inbox, a category, any label, or a search query — and opens the matching Gmail search in one click.

![Postbar panel](docs/screenshots/panel-ru-light.png)

## Why another Gmail menu bar app?

The existing open-source options are good inspiration, but they either own the whole inbox experience or keep new-mail counts per account. Postbar is deliberately narrower:

- **Exact feed counts, not estimates.** Gmail returns an exact `messagesUnread` count for a label via `labels.get`. Postbar fetches it once per watched list or label, with no mailbox scan and no message bodies fetched.
- **Any number of feeds.** Important and unread, Inbox, Starred, All unread, Sent, Drafts, Spam, Trash, Gmail categories, user labels, or a search query.
- **Per-feed menu bar control.** Every feed lives in the panel; each feed has its own **Menu bar** checkbox. Check two and the menu bar shows two numbers; check none and it quietly shows the icon.
- **Your own OAuth client.** No shared OAuth project, no bundled credentials, no server. You create a Desktop OAuth client in your own Google Cloud project and keep the secret in Keychain.
- **Read-only by construction.** `gmail.readonly` only. Postbar cannot send, archive, delete, or modify mail.
- **Small enough to audit.** SwiftUI + AppKit, zero third-party dependencies, ~2 MB binary.
- **No separate counters tab.** Feeds are configured in **Settings → General**.

## Features

- Feeds for Gmail's own lists: **Inbox, Important, Starred, All unread, Sent, Drafts, Spam, Trash**, and the **Personal, Social, Promotions, Updates, Forums** categories.
- Feeds for any Gmail label, including nested labels.
- Feeds for any Gmail search query, such as `is:unread from:example.com`.
- Per-feed **Menu bar** checkbox; all feeds stay visible in the panel.
- The first feed is the default and defines the primary count. Feed order defines the order of numbers in the menu bar.
- Menu bar styles: icon + numbers, numbers only, icon only; optional feed names; optional hiding of zero values; optional hiding of the main app icon. Each number is prefixed with its feed icon, and large counts are shown as real numbers.
- Panel with feed cards and the six latest unread messages of the selected feed (sender, subject, time). Click a message to open it in Gmail.
- Refresh every 30 seconds to 15 minutes; refresh when the panel opens and after sleep.
- Launch at login.
- Global shortcut `⌃⌥M` to open the panel (optional).
- English and Russian UI, following the system language.
- Right-click the menu bar icon for refresh, settings, and quit.

| Panel (light) | Panel (dark) |
| --- | --- |
| ![Panel light](docs/screenshots/panel-ru-light.png) | ![Panel dark](docs/screenshots/panel-ru-dark.png) |

| General and feeds | New feed |
| --- | --- |
| ![Feeds](docs/screenshots/settings-general-ru-light.png) | ![New feed](docs/screenshots/new-feed-ru-light.png) |

| Account | Onboarding |
| --- | --- |
| ![Account](docs/screenshots/settings-account-ru-light.png) | ![Onboarding](docs/screenshots/onboarding-ru-light.png) |

## Security model

Postbar never sees your Google password. Sign-in happens in your default browser using **OAuth 2.0 Authorization Code + PKCE (S256)** and a loopback redirect on `127.0.0.1` with a random port and a validated `state`.

- **Scope:** `https://www.googleapis.com/auth/gmail.readonly` only.
- **Tokens:** stored in the macOS Keychain as generic passwords with `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. The OAuth client secret is stored the same way.
- **No server:** requests go directly from the app to `gmail.googleapis.com` and `oauth2.googleapis.com`.
- **No telemetry:** no analytics, crash reporting, or third-party SDKs.
- **No message bodies:** recent mail is requested with `format=metadata` and only `From`, `Subject`, and `Date` are read. Headers live in memory and are not written to disk.
- **Ephemeral networking:** URL sessions use an ephemeral configuration with no disk cache.
- **No token logging:** tokens are never printed or included in error messages.
- **Single-flight refresh:** concurrent requests share one token refresh.

The OAuth client secret of an installed (desktop) app is not treated as confidential by Google — it ships inside every copy of such an app. Postbar still keeps it in Keychain, out of the repository, and never embeds a shared client. See [Google's native app OAuth guide](https://developers.google.com/identity/protocols/oauth2/native-app).

More details: [SECURITY.md](SECURITY.md).

## Install

### Download

The [latest release](https://github.com/mxshooter/postbar/releases/latest) includes an Apple Silicon build for macOS 14+ (`Postbar-1.1.6-macos-arm64.zip`).

The published build is **ad-hoc signed and not notarized**. If macOS blocks the first launch, right-click `Postbar.app` in Finder and choose **Open**, or allow it in **System Settings → Privacy & Security → Open Anyway**. Do not disable Gatekeeper globally.

You still need your own Google OAuth client; see [Google OAuth setup](#google-oauth-setup).

### Build from source

Requirements: **macOS 14+**, **Xcode 16+** (Swift 6).

```bash
git clone https://github.com/mxshooter/postbar.git
cd postbar
./scripts/build-app.sh
open releases/Postbar.app
```

Move `releases/Postbar.app` to `/Applications` if you want it to stay put and to use **Launch at login**.

The build is ad-hoc signed by default. If macOS asks for Keychain access again after a rebuild, that is the changed code signature; use a stable local signing identity (for example, Xcode's *Sign to Run Locally* or your Developer ID) via `POSTBAR_SIGNING_IDENTITY`:

```bash
POSTBAR_SIGNING_IDENTITY="Apple Development: Your Name (TEAMID)" ./scripts/build-app.sh
```

Postbar is distributed as source and as occasional ad-hoc builds. The local build lands in `releases/Postbar.app`; the folder is kept in the repository, while the built app is ignored by git. There is no auto-updater.

## Google OAuth setup

Postbar uses **your own** Google Cloud OAuth client. This takes about five minutes, once.

1. Create a project at [console.cloud.google.com/projectcreate](https://console.cloud.google.com/projectcreate).
2. Enable the [Gmail API](https://console.cloud.google.com/apis/library/gmail.googleapis.com).
3. In **Google Auth Platform → Audience**, choose **External**, add your Gmail address as a test user, or publish the app.
4. In **Credentials**, create **OAuth client ID → Desktop app**.
5. Download the JSON and import it in Postbar's onboarding window.

No redirect URI needs to be registered: Google allows loopback redirects with an arbitrary port for Desktop clients.

The full walkthrough, including the “Google hasn't verified this app” screen and the Testing-mode 7-day token rule, is in [docs/google-oauth.md](docs/google-oauth.md).

## How feeds work

A **Gmail list or label feed** reads Gmail's own `messagesUnread` value for that list or label. For `IMPORTANT` that is exactly *Important and unread*; for `INBOX` it is unread inbox mail; for a label it is unread messages carrying that label, archived or not. This is exact and cheap: one `labels.get` request per watched list or label refreshes its unread count, while the label list itself is fetched once for names.

A **query feed** runs a Gmail search such as `is:unread from:example.com` and counts all matching messages. It is capped at 1,000 messages per refresh and marked with `≈` when the cap is reached. Add `is:unread` if you only want unread mail.

Manage feeds in **Settings → General → Feeds**:

- add a feed and choose a Gmail list, a label, or a search query,
- choose an SF Symbol,
- check **Menu bar** for each feed whose number should appear in the menu bar,
- reorder by dragging the feed row or with the arrows; the row follows the pointer from the exact grab point.

The feed title is prefilled from the selected Gmail list or label, then stays editable.

The first feed is marked **Default**; the list order also defines the order of numbers in the menu bar. Every feed remains in the panel even when its menu bar checkbox is off. The Gmail picker offers the standard Gmail lists plus your own labels; if Gmail does not expose a list as a label, Postbar falls back to a search-based count. Press refresh in the panel if a label is missing.

The first launch creates one feed: **Important (unread)**. Add Inbox, categories, labels, or queries as needed.

## Architecture

```
Sources/
  Postbar/main.swift              Thin executable
  PostbarKit/
    App/                          AppDelegate, status item, windows
    Auth/                         OAuth + PKCE, loopback listener, Keychain
    Gmail/                        Gmail API client, MailStore
    Model/                        Feed model (Watch), settings, labels, parsing
    Views/                        SwiftUI panel, settings, onboarding
    Support/                      Localization, links, hotkey, login item
    Debug/                        Fixture-based snapshot renderer
Tests/PostbarTests/               Crypto, parsing, links, loopback, feeds
```

- `MailStore` owns polling, list/label feeds, query feeds, and recent headers.
- `AuthSession` owns tokens, refresh, and the Keychain.
- `StatusItemController` renders the AppKit menu bar item and hosts the SwiftUI popover.
- `AppSettings` persists feeds and display preferences in `UserDefaults`.

The code has no third-party dependencies. To add a new feed source, extend `WatchSource` and the resolution switch in `MailStore.refresh()`. To add a new API surface, add a method to `GmailClient`; token handling is centralized.

## Development

```bash
make test        # swift test (31 tests)
make app         # release app bundle in releases/
make run         # build and open
make snapshots   # render docs/screenshots from fixtures
make icon        # regenerate Resources/AppIcon.icns
```

`--snapshot <dir>` renders the panel, settings, onboarding, and the new-feed sheet with fixture data, without Keychain or network access. This is how the screenshots in this README are produced.

CI runs `swift test` and builds the app bundle on `macos-15`.

## Roadmap

- Per-account tabs and multiple Gmail accounts.
- Optional native notifications for new mail.
- Menu bar layouts per display/Space.
- Quick actions (archive, mark read) behind an explicit `gmail.modify` opt-in.
- Signed, notarized releases.

Postbar v1 is intentionally read-only and single-account. Keeping the scope small is what makes the permission set and the code easy to verify.

## Credits

Inspired by [richardpetithory/menumail](https://github.com/richardpetithory/menumail) and [nathnotifia/mail-menubar](https://github.com/nathnotifia/mail-menubar). MenuTab Pro for Gmail was a reference for the menu bar workflow. Postbar is an independent project, not affiliated with Google LLC.

## License

MIT © 2026 mxshooter. See [LICENSE](LICENSE).
