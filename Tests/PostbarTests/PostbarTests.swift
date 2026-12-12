import XCTest
@testable import PostbarKit

final class PKCETests: XCTestCase {
    func testRFC7636Vector() {
        let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
        XCTAssertEqual(PKCE.challenge(for: verifier), "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        XCTAssertTrue(PKCE.isValidVerifier(verifier))
    }

    func testGeneratedVerifierIsValid() {
        let verifier = PKCE.randomURLSafe()
        XCTAssertTrue(PKCE.isValidVerifier(verifier))
        XCTAssertEqual(PKCE.challenge(for: verifier).count, 43)
    }
}

final class OAuthModelTests: XCTestCase {
    func testParsesDesktopClientJSON() throws {
        let json = """
        {
          "installed": {
            "client_id": "123456789012-abcdefghijklmnop.apps.googleusercontent.com",
            "client_secret": "GOCSPX-example",
            "redirect_uris": ["http://localhost"]
          }
        }
        """
        let config = try GoogleClientFile.parse(Data(json.utf8))
        XCTAssertEqual(config.clientID, "123456789012-abcdefghijklmnop.apps.googleusercontent.com")
        XCTAssertEqual(config.clientSecret, "GOCSPX-example")
        XCTAssertTrue(config.isConfigured)
    }

    func testRejectsWebClientJSON() {
        let json = """
        {
          "web": {
            "client_id": "123456789012-abcdefghijklmnop.apps.googleusercontent.com",
            "client_secret": "GOCSPX-example"
          }
        }
        """
        XCTAssertThrowsError(try GoogleClientFile.parse(Data(json.utf8)))
    }

    func testRejectsGarbage() {
        XCTAssertThrowsError(try GoogleClientFile.parse(Data("not json".utf8)))
    }

    func testClientValidation() throws {
        XCTAssertThrowsError(try OAuthClientConfig.validate(clientID: "nope", clientSecret: "x"))
        XCTAssertThrowsError(try OAuthClientConfig.validate(
            clientID: "123456789012-abcdefghijklmnop.apps.googleusercontent.com.evil.example",
            clientSecret: "x"
        ))
        XCTAssertThrowsError(try OAuthClientConfig.validate(
            clientID: "123456789012-abcdefghijklmnop.apps.googleusercontent.com",
            clientSecret: " "
        ))
        let config = try OAuthClientConfig.validate(
            clientID: "  123456789012-abcdefghijklmnop.apps.googleusercontent.com ",
            clientSecret: " secret "
        )
        XCTAssertEqual(config.clientSecret, "secret")
    }
}

final class GmailLabelTests: XCTestCase {
    func testDecodesUnreadCount() throws {
        let json = """
        {
          "id": "Label_projects",
          "name": "Projects",
          "type": "user",
          "messagesTotal": 42,
          "messagesUnread": 7
        }
        """
        let label = try JSONDecoder().decode(GmailLabel.self, from: Data(json.utf8))
        XCTAssertEqual(label.id, "Label_projects")
        XCTAssertEqual(label.name, "Projects")
        XCTAssertEqual(label.messagesUnread, 7)
        XCTAssertEqual(label.messagesTotal, 42)
    }
}

final class WatchTests: XCTestCase {
    private let labels = [
        GmailLabel(id: "IMPORTANT", name: "IMPORTANT", type: "system"),
        GmailLabel(id: "Label_projects", name: "Projects", type: "user"),
        GmailLabel(id: "Label_nested", name: "Projects/Website", type: "user")
    ]

    func testImportantQuery() {
        let watch = Watch(title: "Important", source: .label, value: "IMPORTANT")
        XCTAssertEqual(watch.searchQuery(labels: labels), "is:important is:unread")
    }

    func testInboxQuery() {
        let watch = Watch(title: "Inbox", source: .label, value: "INBOX")
        XCTAssertEqual(watch.searchQuery(labels: labels), "in:inbox is:unread")
    }

    func testUserLabelQuery() {
        let watch = Watch(title: "Projects", source: .label, value: "Label_projects")
        XCTAssertEqual(watch.searchQuery(labels: labels), #"label:"Projects" is:unread"#)
    }

    func testAllUnreadQuery() {
        let watch = Watch(title: "All unread", source: .label, value: "UNREAD")
        XCTAssertEqual(watch.searchQuery(labels: labels), "is:unread")
    }

    func testCategoryQuery() {
        let watch = Watch(title: "Updates", source: .label, value: "CATEGORY_UPDATES")
        XCTAssertEqual(watch.searchQuery(labels: labels), "category:updates is:unread")
    }

    func testSystemListsAreSelectable() {
        for id in GmailSystemLabel.selectableIDs {
            let label = GmailLabel(id: id, name: id, type: "system")
            XCTAssertTrue(GmailSystemLabel.isSelectable(label), "Expected \(id) to be selectable")
            XCTAssertNotNil(GmailSystemLabel.displayName(for: id), "Missing display name for \(id)")
            XCTAssertNotNil(GmailSystemLabel.query(for: id), "Missing Gmail query for \(id)")
        }
    }

    func testQueryWatchIsUsedAsIs() {
        let watch = Watch(title: "Starred", source: .query, value: "is:starred")
        XCTAssertEqual(watch.searchQuery(labels: labels), "is:starred")
    }

    func testSubtitleUsesFriendlySystemName() {
        let watch = Watch(title: "Important", source: .label, value: "IMPORTANT")
        XCTAssertTrue(watch.subtitle(labels: labels).contains("Important"))
    }
}

final class LinkTests: XCTestCase {
    func testSearchURL() {
        let url = GmailLinks.searchURL(email: "you@gmail.com", query: "is:unread label:Projects")
        let text = url.absoluteString
        XCTAssertTrue(text.hasPrefix("https://mail.google.com/mail/u/0/"))
        XCTAssertTrue(text.contains("authuser=you@gmail.com"))
        XCTAssertTrue(text.contains("search/"))
    }

    func testMessageURL() {
        let url = GmailLinks.messageURL(email: nil, id: "abc123")
        XCTAssertEqual(url.absoluteString, "https://mail.google.com/mail/u/0/#all/abc123")
    }

    func testUserLabelFeedOpensLabelView() {
        let watch = Watch(
            title: "github",
            source: .label,
            value: "Label_github",
            labelName: "github"
        )
        let url = GmailLinks.feedURL(email: "me@example.com", watch: watch, labels: [])
        XCTAssertTrue(url.absoluteString.contains("#label/github"))
    }

    func testImportantFeedOpensImportantView() {
        let watch = Watch(title: "Important", source: .label, value: "IMPORTANT")
        let url = GmailLinks.feedURL(email: nil, watch: watch, labels: [])
        XCTAssertTrue(url.absoluteString.hasSuffix("#imp"))
    }

    func testInboxFeedOpensInboxView() {
        let watch = Watch(title: "Inbox", source: .label, value: "INBOX")
        let url = GmailLinks.feedURL(email: nil, watch: watch, labels: [])
        XCTAssertTrue(url.absoluteString.hasSuffix("#inbox"))
    }

    func testQueryFeedUsesEncodedSearch() {
        let watch = Watch(title: "Unread", source: .query, value: "is:unread label:github")
        let url = GmailLinks.feedURL(email: nil, watch: watch, labels: [])
        XCTAssertTrue(url.absoluteString.contains("#search/is%3Aunread%20label%3Agithub"))
    }
}

final class MIMETests: XCTestCase {
    func testBase64UTF8() {
        XCTAssertEqual(MIMEHeader.decode("=?UTF-8?B?0J/RgNC40LLQtdGC?="), "Привет")
    }

    func testQEncodingWindows1251() {
        XCTAssertEqual(MIMEHeader.decode("=?windows-1251?Q?=CF=F0=E8=E2=E5=F2?="), "Привет")
    }

    func testMixedPlainAndEncoded() {
        let value = "Re: =?UTF-8?B?0J/RgNC40LLQtdGC?= =?UTF-8?B?0JzQuNGA?="
        XCTAssertEqual(MIMEHeader.decode(value), "Re: ПриветМир")
    }

    func testSenderParsing() {
        let (name, email) = MailMessage.parseSender("\"Анна Смирнова\" <anna@example.com>")
        XCTAssertEqual(name, "Анна Смирнова")
        XCTAssertEqual(email, "anna@example.com")
    }

    func testSenderWithoutName() {
        let (name, email) = MailMessage.parseSender("projects@example.com")
        XCTAssertEqual(name, "")
        XCTAssertEqual(email, "projects@example.com")
    }
}

final class FormatTests: XCTestCase {
    func testCountFormat() {
        XCTAssertEqual(CountFormat.card(nil), "—")
        XCTAssertEqual(CountFormat.card(0), "0")
        XCTAssertEqual(CountFormat.card(999), "999")
        XCTAssertEqual(CountFormat.card(1_000), "1000")
        XCTAssertEqual(CountFormat.card(12_345), "12345")
        XCTAssertEqual(CountFormat.menuBar(1_000), "1000")
    }
}

final class LoopbackServerTests: XCTestCase {
    func testReceivesAuthorizationCode() async throws {
        let state = "test-state-123"
        let server = try LoopbackServer(expectedState: state)
        let port = try await server.start(timeout: 10)
        defer { server.stop() }

        let url = URL(string: "http://127.0.0.1:\(port)/?code=abc&state=\(state)")!
        let (data, response) = try await URLSession.shared.data(from: url)
        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
        XCTAssertFalse(data.isEmpty)

        let query = try await server.waitForCallback()
        XCTAssertEqual(query["code"], "abc")
        XCTAssertEqual(query["state"], state)
    }

    func testRejectsWrongState() async throws {
        let server = try LoopbackServer(expectedState: "expected")
        let port = try await server.start(timeout: 10)
        defer { server.stop() }

        let url = URL(string: "http://127.0.0.1:\(port)/?code=abc&state=wrong")!
        _ = try? await URLSession.shared.data(from: url)

        do {
            _ = try await server.waitForCallback()
            XCTFail("Expected state mismatch")
        } catch {
            XCTAssertTrue(error is OAuthError)
        }
    }
}

final class SettingsTests: XCTestCase {
    @MainActor
    func testMovesFeedToDropTarget() {
        let suiteName = "postbar.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(store: defaults, preview: true)
        let first = Watch(title: "A", source: .query, value: "a")
        let second = Watch(title: "B", source: .query, value: "b")
        let third = Watch(title: "C", source: .query, value: "c")
        settings.watches = [first, second, third]

        settings.moveWatch(id: third.id, to: first.id)
        XCTAssertEqual(settings.watches.map(\.title), ["C", "A", "B"])

        settings.moveWatch(id: first.id, to: third.id)
        XCTAssertEqual(settings.watches.map(\.title), ["A", "C", "B"])
    }

    @MainActor
    func testSeedsImportantOnce() {
        let suiteName = "postbar.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(store: defaults, preview: true)
        let labels = [
            GmailLabel(id: "IMPORTANT", name: "IMPORTANT", type: "system"),
            GmailLabel(id: "INBOX", name: "INBOX", type: "system"),
            GmailLabel(id: "Label_projects", name: "Projects", type: "user")
        ]

        settings.seedDefaultWatches(labels: labels)
        XCTAssertEqual(settings.watches.map(\.value), ["IMPORTANT"])
        XCTAssertTrue(settings.watches.allSatisfy { $0.inMenuBar })

        settings.watches = []
        settings.seedDefaultWatches(labels: labels)
        XCTAssertTrue(settings.watches.isEmpty)
    }
}
