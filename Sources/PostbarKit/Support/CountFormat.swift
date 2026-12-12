import Foundation

enum CountFormat {
    static func card(_ count: Int?) -> String {
        guard let count else { return "—" }
        return String(count)
    }

    static func menuBar(_ count: Int) -> String {
        String(count)
    }
}
