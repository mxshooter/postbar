# Postbar

**Gmail counters in your macOS menu bar. Read-only. No password. No backend.**

Postbar is a small native menu bar app that answers one question at a glance: *how much unread mail actually matters right now?* It shows separate counts for the Gmail labels you choose — by default **Important** and a label named **github** — and opens the matching Gmail search in one click.

![Postbar panel](docs/screenshots/panel-ru-light.png)

## Why another Gmail menu bar app?

The existing open-source options are good inspiration, but they either own the whole inbox experience or keep new-mail counts per account. Postbar is deliberately narrower:

- **Exact label counters, not estimates.** Gmail's label metadata already contains `messagesUnread` for every label. One `labels.list` call updates all label counters, with no mailbox scan and no message bodies fetched.
- **Several counters in the menu bar at once.** `2 · 5` for Important and GitHub, with an option to print names (`Important 2 · GitHub 5`) and hide zeros.
- **Your own OAuth client.** No shared OAuth project, no bundled credentials, no server. You create a Desktop OAuth client in your own Google Cloud project and keep the secret in Keychain.
- **Read-only by construction.** `gmail.readonly` only. Postbar cannot send, archive, delete, or modify mail.
- **Small enough to audit.** SwiftUI + AppKit, zero third-party dependencies, ~2 MB binary.
- **Configurable.** Any Gmail label or search query can become a counter, in the panel or the menu bar.

## Features

- Separate menu bar counters for any set of Gmail labels or queries.
- Defaults after the first sign-in: **Important (unread)** and, if present, the **github** label.
- Optional counter names in the menu bar, zero-count hiding, and reordering.
- Panel with counter cards and the six latest unread inbox headers (sender, subject, time). Click opens Gmail.
- Refresh every 30 seconds to 15 minutes; refresh when the panel opens and after sleep.
- Launch at login.
- Global shortcut `⌃⌥M` to open the panel (optional).
- English and Russian UI, following the system language.
- Right-click the menu bar icon for refresh, settings, and quit.

| Panel (light) | Panel (dark) |
| --- | --- |
| ![Panel light](docs/screenshots/panel-ru-light.png) | ![Panel dark](docs/screenshots/panel-ru-dark.png) |

| Counters | Account | Onboarding |
| --- | --- | --- |
| ![Counters](docs/screenshots/settings-watches-ru-light.png) | ![Account](docs/screenshots/settings-account-ru-light.png) | ![Onboarding](docs/screenshots/onboarding-ru-light.png) |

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

Requirements: **macOS 14+**, **Xcode 16+** (Swift 6).

```bash
git clone https://github.com/mxshooter/postbar.git
cd postbar
./scripts/build-app.sh
open dist/Postbar.app
```

Move `Postbar.app` to `/Applications` if you want it to stay put and to use **Launch at login**.

The build is ad-hoc signed by default. If macOS asks for Keychain access again after a rebuild, that is the changed code signature; use a stable local signing identity (for example, Xcode's *Sign to Run Locally* or your Developer ID) via `POSTBAR_SIGNING_IDENTITY`:

```bash
POSTBAR_SIGNING_IDENTITY="Apple Development: Your Name (TEAMID)" ./scripts/build-app.sh
```

Postbar is distributed as source. There are no release binaries yet and no auto-updater.

## Google OAuth setup

Postbar uses **your own** Google Cloud OAuth client. This takes about five minutes, once.

1. Create a project at [console.cloud.google.com/projectcreate](https://console.cloud.google.com/projectcreate).
2. Enable the [Gmail API](https://console.cloud.google.com/apis/library/gmail.googleapis.com).
3. In **Google Auth Platform → Audience**, choose **External**, add your Gmail address as a test user, or publish the app.
4. In **Credentials**, create **OAuth client ID → Desktop app**.
5. Download the JSON and import it in Postbar's onboarding window.

No redirect URI needs to be registered: Google allows loopback redirects with an arbitrary port for Desktop clients.

The full walkthrough, including the “Google hasn't verified this app” screen and the Testing-mode 7-day token rule, is in [docs/google-oauth.md](docs/google-oauth.md).

## How counters work

A **label counter** reads Gmail's own `messagesUnread` value for that label. For `IMPORTANT` that is exactly *Important and unread*. For a label named `github` it is the number of unread messages carrying that label, archived or not. This is exact and cheap: one `labels.list` request refreshes every label counter.

A **query counter** runs a Gmail search such as `is:unread from:github.com` and counts all matching messages. It is capped at 1,000 messages per refresh and marked with `≈` when the cap is reached. Add `is:unread` if you only want unread mail.

Counter settings live in **Settings → Counters**:

- add a label or query,
- choose an SF Symbol,
- show it in the menu bar, in the panel, or both,
- reorder with the arrows.

Menu bar display is configured in **Settings → General**: icon + counts, counts only, or icon only; optional names; optional zero hiding.

![Counters settings](docs/screenshots/settings-watches-ru-light.png)

## Architecture

```
Sources/
  Postbar/main.swift              Thin executable
  PostbarKit/
    App/                          AppDelegate, status item, windows
    Auth/                         OAuth + PKCE, loopback listener, Keychain
    Gmail/                        Gmail API client, MailStore
    Model/                        Watch, settings, labels, message parsing
    Views/                        SwiftUI panel, settings, onboarding
    Support/                      Localization, links, hotkey, login item
    Debug/                        Fixture-based snapshot renderer
Tests/PostbarTests/               Crypto, parsing, links, loopback, seeding
```

- `MailStore` owns polling, label counters, query counters, and recent headers.
- `AuthSession` owns tokens, refresh, and the Keychain.
- `StatusItemController` renders the AppKit menu bar item and hosts the SwiftUI popover.
- `AppSettings` persists counters and display preferences in `UserDefaults`.

The code has no third-party dependencies. To add a new counter type, extend `WatchSource` and the resolution switch in `MailStore.refresh()`. To add a new API surface, add a method to `GmailClient`; token handling is centralized.

## Development

```bash
make test        # swift test (22 tests)
make app         # release app bundle in dist/
make run         # build and open
make snapshots   # render docs/screenshots from fixtures
make icon        # regenerate Resources/AppIcon.icns
```

`--snapshot <dir>` renders the panel, settings, and onboarding with fixture data, without Keychain or network access. This is how the screenshots in this README are produced.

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
