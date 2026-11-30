#if os(iOS)
import Combine
import UIKit
import UserNotifications

/// Keeps Hivee's notifications in step with the app: the app icon's badge shows the unread total,
/// a room's notifications go once it is on screen, and tapping a notification opens its room.
@MainActor
final class AppNotifications {
    private let store: ChatRoomStore
    private var subscriptions = Set<AnyCancellable>()

    init(store: ChatRoomStore) {
        self.store = store
        // The first value is the empty one from before the engine's counts are read; each later
        // change, and each read of the engine's counts even when nothing changed, sets the badge.
        store.$unreadCounts
            .dropFirst()
            .map { $0.values.reduce(0, +) }
            .merge(with: store.unreadCountsRead.map { [unowned store] in store.unreadCounts.values.reduce(0, +) })
            .sink { total in
                NotificationBadge.set(total)
                Task { try? await UNUserNotificationCenter.current().setBadgeCount(total) }
            }
            .store(in: &subscriptions)
        store.$openRoomID
            .compactMap { $0 }
            .sink { Self.removeNotifications(of: $0) }
            .store(in: &subscriptions)
        // Back from the background: the open room's notifications go, and so do any the extension
        // delivered only because every push must show something (it removes them itself too).
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                let room = self?.store.openRoomID?.uuidString
                Self.removeDelivered { $0.userInfo[NotificationWire.seenKey] as? Bool == true || $0.threadIdentifier == room }
            }
            .store(in: &subscriptions)
    }

    /// A tapped notification's room, from the id the notification extension put in it.
    func open(roomID raw: String?) {
        guard let raw, let id = UUID(uuidString: raw) else { return }
        store.roomToShow = id
    }

    /// Removes delivered notifications that match, with one look at what is delivered.
    private static func removeDelivered(where matches: @escaping @Sendable (UNNotificationContent) -> Bool) {
        let center = UNUserNotificationCenter.current()
        Task {
            let ids = await center.deliveredNotifications().filter { matches($0.request.content) }.map(\.request.identifier)
            if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
        }
    }

    /// Notifications showing messages that were deleted, so their text doesn't stay on screen.
    func removeNotifications(forMessages itemIDs: Set<Int64>) {
        Self.removeDelivered { content in
            (content.userInfo[NotificationWire.itemIDsKey] as? [Int64])?.contains(where: itemIDs.contains) == true
        }
    }

    /// A room's notifications, when it is opened or deleted.
    func removeNotifications(ofRoom room: UUID) {
        Self.removeNotifications(of: room)
    }

    private static func removeNotifications(of room: UUID) {
        removeDelivered { $0.threadIdentifier == room.uuidString }
    }
}
#endif
