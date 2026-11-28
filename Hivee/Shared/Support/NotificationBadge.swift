#if os(iOS)
import Foundation

/// The unread total behind the app icon's badge, kept in the App Group so the notification
/// extension can count up from it while the app is suspended. The app sets it from the engine's
/// counts whenever they change, which corrects anything counted twice or read elsewhere.
nonisolated enum NotificationBadge {
    private static let defaults = UserDefaults(suiteName: SharedContainer.groupIdentifier)
    private static let key = "notifications.badge"

    static var count: Int { defaults?.integer(forKey: key) ?? 0 }

    static func set(_ count: Int) {
        defaults?.set(max(0, count), forKey: key)
    }

    /// Counts messages a notification shows and returns the new total.
    static func add(_ messages: Int) -> Int {
        let total = count + messages
        set(total)
        return total
    }
}
#endif
