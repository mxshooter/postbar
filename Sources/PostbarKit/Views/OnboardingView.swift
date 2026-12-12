import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct OnboardingView: View {
    @ObservedObject var auth: AuthSession
    let onDone: () -> Void

    @State private var showManualFields = false
    @State private var showImporter = false
    @State private var clientID = ""
    @State private var clientSecret = ""
    @State private var localError: String?
    @State private var editingClient = false

    private let consoleURL = URL(string: "https://console.cloud.google.com/projectcreate")!
    private let gmailAPIURL = URL(string: "https://console.cloud.google.com/apis/library/gmail.googleapis.com")!
    private let credentialsURL = URL(string: "https://console.cloud.google.com/apis/credentials")!

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                securityCard
                stepOne
                stepTwo
                footer
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
        .frame(width: 560, height: 720)
        .background(PanelBackground())
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false,
            onCompletion: handleImport
        )
        .onChange(of: auth.status) { _, newValue in
            if newValue == .signedIn {
                onDone()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            LogoMark(size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text("Postbar")
                    .font(.system(size: 19, weight: .semibold))
                Text(T("Gmail counts in your menu bar.", "Счётчики Gmail в строке меню."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(T("Private by design", "Приватность по умолчанию"))
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.primary.opacity(0.05)))
        }
    }

    private var securityCard: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: "lock.shield")
                    .font(.system(size: 11, weight: .medium))
                Text(T("Your mail stays yours", "Ваша почта остаётся вашей"))
                    .font(.system(size: 11.5, weight: .semibold))
            }
            SecurityBullet(
                symbol: "key",
                text: T(
                    "The app never sees your Google password. Sign-in happens in your browser with OAuth 2.0 and PKCE.",
                    "Приложение никогда не видит пароль Google. Вход проходит в браузере по OAuth 2.0 и PKCE."
                )
            )
            SecurityBullet(
                symbol: "eye.slash",
                text: T(
                    "Only gmail.readonly: label counts and message headers. No sending, deleting, or modifying.",
                    "Только gmail.readonly: счётчики меток и заголовки писем. Без отправки, удаления и изменений."
                )
            )
            SecurityBullet(
                symbol: "externaldrive",
                text: T(
                    "Tokens are kept in the macOS Keychain. There is no Postbar server and no analytics.",
                    "Токены хранятся в macOS Keychain. Сервера Postbar и аналитики нет."
                )
            )
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.7)
        )
    }

    private var stepOne: some View {
        StepCard(number: 1, title: T("Create a Google OAuth client", "Создайте OAuth-клиент Google")) {
            VStack(alignment: .leading, spacing: 11) {
                Text(T(
                    "One-time setup, about five minutes. The app talks to your own Google Cloud project directly.",
                    "Один раз, около пяти минут. Приложение обращается к вашему проекту Google Cloud напрямую."
                ))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 5) {
                    instruction("1", T("Create a project and enable the Gmail API.", "Создайте проект и включите Gmail API."))
                    instruction("2", T("Google Auth Platform → Audience: External, add your Gmail as a test user.", "Google Auth Platform → Audience: External, добавьте свой Gmail как тестового пользователя."))
                    instruction("3", T("Credentials → Create credentials → OAuth client ID → Desktop app.", "Credentials → Create credentials → OAuth client ID → Desktop app."))
                    instruction("4", T("Import the downloaded JSON with the client ID and secret.", "Импортируйте скачанный JSON с client ID и secret."))
                }

                HStack(spacing: 7) {
                    SecondaryButton(title: T("Cloud Console", "Cloud Console"), symbol: "arrow.up.right") {
                        NSWorkspace.shared.open(consoleURL)
                    }
                    SecondaryButton(title: "Gmail API", symbol: "arrow.up.right") {
                        NSWorkspace.shared.open(gmailAPIURL)
                    }
                    SecondaryButton(title: T("Credentials", "Credentials"), symbol: "arrow.up.right") {
                        NSWorkspace.shared.open(credentialsURL)
                    }
                    Spacer()
                }

                if auth.hasClient && !editingClient {
                    HStack(spacing: 7) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.green)
                        Text(T("OAuth client saved", "OAuth-клиент сохранён"))
                            .font(.system(size: 11, weight: .medium))
                        Text(auth.clientID ?? "")
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                        Spacer()
                        SecondaryButton(title: T("Replace", "Заменить")) {
                            editingClient = true
                        }
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.green.opacity(0.06)))
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 7) {
                            SecondaryButton(title: T("Import client JSON…", "Импортировать JSON…"), symbol: "doc.badge.plus") {
                                showImporter = true
                            }
                            SecondaryButton(title: T("Paste manually", "Ввести вручную"), symbol: "keyboard") {
                                withAnimation(.easeOut(duration: 0.15)) {
                                    showManualFields.toggle()
                                }
                            }
                            Spacer()
                        }

                        if showManualFields {
                            VStack(alignment: .leading, spacing: 6) {
                                TextField(T("Client ID", "Client ID"), text: $clientID)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 10.5, design: .monospaced))
                                TextField(T("Client secret", "Client secret"), text: $clientSecret)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 10.5, design: .monospaced))
                                HStack {
                                    Text(T(
                                        "Stored in your Keychain. Desktop-app secrets are not confidential to Google.",
                                        "Хранится в Keychain. Google не считает secret desktop-приложения конфиденциальным."
                                    ))
                                    .font(.system(size: 9))
                                    .foregroundStyle(.tertiary)
                                    Spacer()
                                    SecondaryButton(title: T("Save", "Сохранить"), symbol: "checkmark") {
                                        saveManualClient()
                                    }
                                }
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.025)))
                        }

                        if let localError {
                            Text(localError)
                                .font(.system(size: 10))
                                .foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private var stepTwo: some View {
        StepCard(number: 2, title: T("Sign in with Google", "Войдите через Google")) {
            VStack(alignment: .leading, spacing: 10) {
                Text(T(
                    "A browser window opens. Google may warn that the app is not verified — expected for a personal OAuth client. Choose Advanced → Continue.",
                    "Откроется браузер. Предупреждение Google о непроверенном приложении ожидаемо: выберите «Дополнительно» → «Перейти»."
                ))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

                if auth.isSignedIn {
                    HStack(spacing: 7) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        Text(auth.email ?? T("Connected", "Подключено"))
                            .font(.system(size: 11.5, weight: .medium))
                        Spacer()
                    }
                    .padding(9)
                    .background(RoundedRectangle(cornerRadius: 8).fill(Color.green.opacity(0.06)))
                } else {
                    PrimaryButton(
                        title: auth.isSigningIn
                            ? T("Waiting for browser…", "Жду подтверждения в браузере…")
                            : T("Sign in with Google", "Войти через Google"),
                        symbol: auth.isSigningIn ? nil : "person.crop.circle",
                        action: auth.signIn
                    )
                    .disabled(!auth.hasClient || auth.isSigningIn)
                    .opacity(auth.hasClient ? 1 : 0.45)

                    HStack(spacing: 10) {
                        if auth.isSigningIn {
                            Button(T("Cancel", "Отмена"), action: auth.cancelSignIn)
                                .buttonStyle(.plain)
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                        } else if !auth.hasClient {
                            Text(T("Add an OAuth client above first.", "Сначала добавьте OAuth-клиент выше."))
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }
                        Spacer()
                    }
                }

                if let error = auth.lastError {
                    Text(error)
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(T(
                    "Heads-up: an OAuth app in Testing mode expires Gmail access after seven days. Publish it (Audience → Publish) to keep the connection.",
                    "Важно: в режиме Testing доступ к Gmail истекает через 7 дней. Опубликуйте приложение (Audience → Publish)."
                ))
                .font(.system(size: 9.5))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Text(T("Postbar \(AppInfo.version)", "Postbar \(AppInfo.version)"))
                .font(.system(size: 9.5))
                .foregroundStyle(.tertiary)
            Spacer()
            Button(T("Source code", "Исходный код")) {
                NSWorkspace.shared.open(AppInfo.repositoryURL)
            }
            .buttonStyle(.plain)
            .font(.system(size: 9.5))
            .foregroundStyle(.secondary)
            Button(T("OAuth guide", "Инструкция по OAuth")) {
                NSWorkspace.shared.open(AppInfo.oauthGuideURL)
            }
            .buttonStyle(.plain)
            .font(.system(size: 9.5))
            .foregroundStyle(.secondary)
        }
    }

    private func instruction(_ number: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Text(number)
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 14, height: 14)
                .background(Circle().fill(Color.primary.opacity(0.06)))
            Text(text)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func saveManualClient() {
        do {
            let config = try OAuthClientConfig.validate(clientID: clientID, clientSecret: clientSecret)
            try auth.saveClient(config)
            localError = nil
            showManualFields = false
            editingClient = false
        } catch {
            localError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let config = try GoogleClientFile.parse(data)
                try auth.saveClient(config)
                localError = nil
                editingClient = false
                showManualFields = false
            } catch {
                localError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        case .failure(let error):
            localError = error.localizedDescription
        }
    }
}

private struct StepCard<Content: View>: View {
    let number: Int
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Text(String(number))
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(Color.primary.opacity(0.06)))
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
            }
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.025))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.055), lineWidth: 0.7)
        )
    }
}
