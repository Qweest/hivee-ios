import OSLog
import UserNotifications

/// iOS runs this for every message push before showing it. The push carries only the server's
/// placeholder text and an encrypted pointer; this replaces the placeholder with the room and the
/// message, read through the extension's own engine session. When the message can't be read in
/// time, it shows the room (if known) with “New message”, quietly.
nonisolated final class NotificationService: UNNotificationServiceExtension, @unchecked Sendable {
    private let lock = NSLock()
    private var contentHandler: ((UNNotificationContent) -> Void)?
    private var fallback: UNNotificationContent?
    /// iOS allows about 30 seconds; the rest is left for suspending the engine and handing over. Up
    /// to 16 of these can go to waiting for the app's engine.
    private static let budget: TimeInterval = 25

    override func didReceive(_ request: UNNotificationRequest,
                             withContentHandler contentHandler: @escaping (UNNotificationContent) -> Void) {
        let original = request.content
        ExtensionTrace.note("push received")
        let fallback = Self.content(original, room: nil, lines: [])
        lock.withLock {
            self.contentHandler = contentHandler
            self.fallback = fallback
        }
        guard let pointer = NotificationWire.pointer(original.userInfo) else {
            ExtensionTrace.note("no pointer")
            deliver(fallback)
            return
        }
        let deadline = Date().addingTimeInterval(Self.budget)
        Task {
            let outcome = await NotificationEngine.shared.receive(nonce: pointer.nonce, message: pointer.message, until: deadline)
            switch outcome {
            case .alreadySeen(let room):
                // Hivee received the message and it was seen, so this one goes again at once.
                deliver(Self.seen(Self.content(original, room: room, lines: [])), removingAfterwards: request.identifier)
            case .nothing(let room):
                deliver(Self.content(original, room: room, lines: []))
            case .messages(let messages, let room, let isNew):
                deliver(Self.content(original, room: room, lines: messages.map(NotificationWire.preview),
                                     itemIDs: messages.map(\.itemID), countsOnBadge: isNew))
            }
        }
    }

    override func serviceExtensionTimeWillExpire() {
        ExtensionTrace.note("time expired")
        if let fallback = lock.withLock({ fallback }) { deliver(fallback) }
    }

    /// Hands content to iOS once; later calls do nothing. Every push has to show something, so one
    /// with nothing new is delivered quietly and then removed again; Hivee also removes any left
    /// over (marked `seen`) when it becomes active.
    private func deliver(_ content: UNNotificationContent, removingAfterwards identifier: String? = nil) {
        let handler = lock.withLock {
            let handler = contentHandler
            contentHandler = nil
            return handler
        }
        guard let handler else { return }
        ExtensionTrace.note("delivered: \(identifier != nil ? "seen, removing" : content.interruptionLevel == .passive ? "fallback" : "message"); memory \(ExtensionTrace.memory)")
        handler(content)
        if let identifier {
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) {
                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [identifier])
            }
        }
    }

    /// A notification for something already seen: quiet, without a badge, marked for removal.
    private static func seen(_ content: UNNotificationContent) -> UNNotificationContent {
        let seen = (content.mutableCopy() as? UNMutableNotificationContent) ?? UNMutableNotificationContent()
        seen.userInfo[NotificationWire.seenKey] = true
        seen.badge = nil
        seen.sound = nil
        seen.interruptionLevel = .passive
        return seen
    }


    /// The room's emoji and name as the title and the newest messages as lines. Without messages
    /// it reads “New message” and arrives quietly, without a sound or lighting the screen.
    private static func content(_ original: UNNotificationContent, room: NotificationRoom?,
                                lines: [String], itemIDs: [Int64] = [], countsOnBadge: Bool = true) -> UNNotificationContent {
        let content = (original.mutableCopy() as? UNMutableNotificationContent) ?? UNMutableNotificationContent()
        content.title = room.map { "\($0.emoji) \($0.name)" } ?? "Hivee"
        content.subtitle = ""
        if let room {
            content.threadIdentifier = room.id.uuidString
            content.userInfo[NotificationWire.roomIDKey] = room.id.uuidString
        } else {
            // Nothing to open and no room to clear it with: Hivee removes it when it next becomes active.
            content.userInfo[NotificationWire.seenKey] = true
        }
        if !itemIDs.isEmpty { content.userInfo[NotificationWire.itemIDsKey] = itemIDs }
        if lines.isEmpty {
            content.body = String(localized: "New message")
            content.sound = nil
            content.interruptionLevel = .passive
        } else {
            content.body = lines.suffix(4).joined(separator: "\n")
            content.badge = NSNumber(value: countsOnBadge ? NotificationBadge.add(lines.count) : NotificationBadge.count)
            content.sound = .default
            content.interruptionLevel = .active
        }
        return content
    }
}
