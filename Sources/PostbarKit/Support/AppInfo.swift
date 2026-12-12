import Foundation

enum AppInfo {
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1.2"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "4"
    }

    static let repositoryURL = URL(string: "https://github.com/mxshooter/postbar")!
    static let issuesURL = URL(string: "https://github.com/mxshooter/postbar/issues")!
    static let oauthGuideURL = URL(string: "https://github.com/mxshooter/postbar/blob/main/docs/google-oauth.md")!
}
