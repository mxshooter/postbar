# Google OAuth setup for Postbar

Postbar uses your own Google Cloud project. There is no Postbar server and no shared OAuth client, so Google sees an app that you created and control. The app only asks for `gmail.readonly`.

The whole setup takes about five minutes and is done once.

## 1. Create a project

Open [console.cloud.google.com/projectcreate](https://console.cloud.google.com/projectcreate), create a project (for example, `postbar`), and select it in the project picker.

## 2. Enable the Gmail API

Open [console.cloud.google.com/apis/library/gmail.googleapis.com](https://console.cloud.google.com/apis/library/gmail.googleapis.com) and click **Enable**.

## 3. Configure Google Auth Platform

Open **Google Auth Platform** in the Cloud console. The exact navigation changes from time to time; look for **Branding**, **Audience**, **Clients**, and **Data Access**.

1. Fill in the app name and your contact email. A logo is not required and may trigger brand verification.
2. Set the audience to **External** for a personal Gmail account.
3. Add your Gmail address under **Test users** if you keep the app in **Testing**.
4. Keep the requested scope as `.../auth/gmail.readonly`. Postbar does not request anything else.

For a Google Workspace account, an administrator may allow **Internal** audience instead. In that case the app is limited to users in your organization and does not show the unverified-app warning.

## 4. Create a Desktop OAuth client

Open **Credentials → Create credentials → OAuth client ID**, choose **Desktop app**, and create it.

Download the JSON file. It looks like this:

```json
{
  "installed": {
    "client_id": "123456789012-abcdefghijklmnop.apps.googleusercontent.com",
    "client_secret": "GOCSPX-…",
    "redirect_uris": ["http://localhost"]
  }
}
```

Do not create a **Web application** client: Postbar uses a loopback redirect on a random port, which Google supports for Desktop clients. You do not need to register a redirect URI manually.

## 5. Connect Postbar

1. Launch Postbar. On first launch the onboarding window opens.
2. Click **Import client JSON…** and choose the downloaded file, or paste the client ID and secret manually.
3. Click **Sign in with Google**. Your browser opens Google's consent page.
4. Google may show **“Google hasn't verified this app”**. This is expected for a personal OAuth client. Choose **Advanced → Continue** only if you created the client yourself.
5. Return to Postbar. It reads your labels and adds the default feed.

The client ID and secret are stored in the macOS Keychain. The secret is not committed to any repository.

## Testing vs. published apps

Google treats OAuth apps in two relevant ways:

- **Testing** (Audience → Testing): only added test users can sign in, and refresh tokens expire after **7 days**. Postbar asks you to sign in again when that happens. This is fine for trying the app.
- **Published** (Audience → Publish): long-lived refresh tokens, but an app using a restricted Gmail scope that has not completed Google verification still shows the warning screen and is limited to a small number of users. For personal use this is usually the better long-term option.

If you use Postbar every day, publish the app in your own project so you do not reconnect every week. You do not need to submit for verification just to use it yourself.

## Troubleshooting

**`redirect_uri_mismatch`**  
The OAuth client is not of type **Desktop app**, or a web client was imported. Create a Desktop client and import its JSON.

**`access_denied` / “Access blocked”**  
Your Gmail address is not a test user while the app is in Testing, or a Workspace administrator blocks unverified apps. Add the address under Audience → Test users, publish the app, or use an Internal client in a Workspace project.

**`invalid_grant` after a week**  
The Testing-mode refresh token expired. Click **Reconnect** in Postbar. Publishing the OAuth app avoids the weekly expiry.

**Keychain asks for permission after every rebuild**  
Ad-hoc signatures change when the binary changes. Use a stable signing identity (`POSTBAR_SIGNING_IDENTITY`) or a Developer ID certificate. This is a local code-signing issue, not a Google issue.

**No labels or feeds**

Open the panel once and press refresh. The label list is fetched from Gmail. Add or fix a feed in **Settings → General → Feeds**. Standard Gmail lists are always offered; a list Gmail does not expose as a label is counted with a search query.

## What Postbar stores

- OAuth client ID and secret: Keychain.
- Access and refresh tokens: Keychain.
- Cached label names: `UserDefaults`, no message content.
- Recent unread headers (sender, subject, date): memory only.
- No analytics, no crash reports, no third-party servers.

You can revoke access at any time at [myaccount.google.com/permissions](https://myaccount.google.com/permissions). Signing out in Postbar deletes the local tokens.

## Reference

- [OAuth 2.0 for native apps](https://developers.google.com/identity/protocols/oauth2/native-app)
- [Gmail API scopes](https://developers.google.com/workspace/gmail/api/auth/scopes)
- [Gmail labels reference](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.labels)
