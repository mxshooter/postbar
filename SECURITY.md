# Security policy

## Reporting a vulnerability

Please use GitHub's private vulnerability reporting:

**https://github.com/mxshooter/postbar/security/advisories/new**

Do not open a public issue for a vulnerability that could put users at risk. Include the version, macOS version, reproduction steps, and impact. You will get an acknowledgement as soon as possible.

## Design

Postbar is a local macOS app. It has no backend, no accounts, no analytics, and no third-party dependencies.

### Authentication

- OAuth 2.0 Authorization Code flow with **PKCE S256**.
- The authorization code is received by a temporary listener bound to `127.0.0.1` on a random port.
- The `state` parameter is generated from 24 random bytes and validated before the code is exchanged.
- The code verifier is 48 random bytes, base64url encoded, and never leaves the process except in the token exchange over TLS.
- No password ever enters the app. Google's page runs in the user's default browser.
- Token exchange and refresh use `URLSessionConfiguration.ephemeral`, with no disk cache and no cookie storage.
- Token refresh is single-flight; concurrent requests share one refresh task.

### Authorization

The only requested scope is:

```
https://www.googleapis.com/auth/gmail.readonly
```

Postbar can read labels, message metadata, and message headers. It cannot send, delete, archive, label, or modify mail. v1 has no opt-in for broader scopes.

### Data at rest

| Data | Location | Protection |
| --- | --- | --- |
| OAuth client ID + secret | macOS Keychain | `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` |
| Access + refresh tokens | macOS Keychain | `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` |
| Feed definitions and display settings | `UserDefaults` | macOS user account |
| Cached label names | `UserDefaults` | macOS user account |
| Recent unread headers | Memory only | Not written to disk |

Message bodies are never requested. Recent messages use Gmail's `format=metadata` with only `From`, `Subject`, and `Date` headers; the snippet is not displayed or persisted.

### Data in transit

- All requests go directly to `https://gmail.googleapis.com` and `https://oauth2.googleapis.com`.
- There is no Postbar proxy, telemetry endpoint, or third-party SDK.
- Tokens are never logged. Error messages contain Google's error text, not credentials.

### OAuth client secret

Google does not treat the client secret of an installed/desktop app as confidential; it ships inside every copy of the app. Postbar nevertheless:

- never embeds a shared client in the repository,
- stores the secret in Keychain,
- asks each user to create their own Google Cloud client.

This keeps the app independent from a maintainer-owned OAuth project and makes the permission grant auditable in the user's own Google account.

## Build and distribution

- Source builds and published GitHub releases are **ad-hoc signed and not notarized**. Gatekeeper may block the first launch; use the per-app **Open Anyway** flow. Verify the SHA-256 published in the release notes if provided.
- The project does not use an auto-updater. Users are responsible for checking releases or rebuilding.
- CI runs `swift test` and a release app build on every push.
- The repository contains no prebuilt app bundle. Release assets are attached to GitHub Releases; the only binary asset in the repository is the generated app icon (`Resources/AppIcon.icns`), reproducible with `make icon`.

### App Sandbox

The default build is **not sandboxed**. The OAuth callback requires a loopback listener, and the app is distributed outside the App Store, either from source or as an ad-hoc GitHub release. A future signed distribution can enable App Sandbox with `com.apple.security.network.client` and `com.apple.security.network.server` entitlements; that is not enabled in v1 and should not be assumed.

## Threat model

Postbar protects against:

- a third-party service learning Gmail credentials (there is no password and no third-party server),
- a malicious OAuth client intercepting the authorization code (PKCE + state + loopback),
- broad mailbox access (read-only scope),
- casual inspection of settings files (tokens are in Keychain, not defaults),
- token leakage through logs (no token logging).

Postbar does **not** protect against:

- a compromised macOS account or an attacker who can read the unlocked Keychain,
- malicious browser extensions or a compromised browser during sign-in,
- a compromised Google account,
- a modified local build of the app (build from source or verify the signer),
- Google-side retention or policy changes.

## Revoking access

- In Postbar: **Settings → Account → Sign out** deletes local tokens.
- In Google: [myaccount.google.com/permissions](https://myaccount.google.com/permissions) revokes the app's grant for the account.
- Deleting the app removes the binary; Keychain items may remain until removed in Keychain Access (`com.mxshooter.postbar`).

## Supported versions

Only the latest source revision is supported. There are no long-term support branches yet.
