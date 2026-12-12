import Foundation

enum CountFormat {
    static func card(_ count: Int?) -> String {
        guard let count else { return "—" }
        return count > 999 ? "999+" : String(count)
    }

    static func menuBar(_ count: Int) -> String {
        count > 999 ? "999+" : String(count)
    }
}
