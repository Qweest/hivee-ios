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
        store.$unreadCounts
            .map { $0.values.reduce(0, +) }
            .removeDuplicates()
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
                if let id = self?.store.openRoomID { Self.removeNotifications(of: id) }
                Self.removeSeenNotifications()
            }
            .store(in: &subscriptions)
    }

    /// A tapped notification's room, from the id the notification extension put in it.
    func open(roomID raw: String?) {
        guard let raw, let id = UUID(uuidString: raw) else { return }
        store.roomToShow = id
    }

    private static func removeSeenNotifications() {
        let center = UNUserNotificationCenter.current()
        Task {
            let ids = await center.deliveredNotifications()
                .filter { $0.request.content.userInfo["seen"] as? Bool == true }.map(\.request.identifier)
            if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
        }
    }

    private static func removeNotifications(of room: UUID) {
        let center = UNUserNotificationCenter.current()
        Task {
            let delivered = await center.deliveredNotifications()
            let ids = delivered.filter { $0.request.content.threadIdentifier == room.uuidString }.map(\.request.identifier)
            if !ids.isEmpty { center.removeDeliveredNotifications(withIdentifiers: ids) }
        }
    }
}
#endif
