import Foundation

/// A message as the room shows it.
struct ChatMessage: Identifiable, Equatable, Sendable {
    /// Stable for the message's life on screen, including after a sent message is stored.
    let id: String
    /// The engine's id once the message is stored; nil while it is only on screen.
    var itemID: Int64?
    let isOutgoing: Bool
    let text: String
    let date: Date
    var isFailed: Bool
    /// Arrived from the other person while the room was following live updates, rather than with
    /// a history load. Only such messages pop into view; the flag matters only when one first
    /// appears, so later updates and reloads may clear it.
    var arrivedLive = false

    /// A message just written here, before the engine has stored it.
    static func local(text: String, date: Date = .now) -> ChatMessage {
        ChatMessage(id: "local-\(UUID().uuidString)", itemID: nil, isOutgoing: true, text: text, date: date, isFailed: false)
    }

    /// A message the engine has stored.
    static func stored(itemID: Int64, isOutgoing: Bool, text: String, date: Date, isFailed: Bool = false) -> ChatMessage {
        ChatMessage(id: "item-\(itemID)", itemID: itemID, isOutgoing: isOutgoing, text: text, date: date, isFailed: isFailed)
    }
}

/// A room's messages, oldest first, combining what the engine stored with what was just written
/// here. Each message appears once, keeps its identity on screen, and keeps its place.
struct Conversation: Equatable, Sendable {
    private(set) var messages: [ChatMessage] = []
    /// Goes up for each message sent here or arriving live, never for a history load, so the
    /// room can bring genuinely new messages into view without reacting to reloads.
    private(set) var newMessageCount = 0
    /// Stored messages deleted here whose deletion the engine has not confirmed yet. Reloads and
    /// updates leave them out, so a deleted message never comes back while the engine catches up.
    private(set) var deletingItemIDs: Set<Int64> = []

    init(messages: [ChatMessage] = []) {
        self.messages = messages
    }

    /// Replaces the stored part with freshly loaded history. Messages still only on screen (being
    /// sent, or failed before the engine stored them), and any newer than the history, which
    /// arrived while it loaded, stay at the end.
    mutating func load(_ history: [ChatMessage]) {
        let history = history.filter { !isBeingDeleted($0) }
        let existing = Dictionary(messages.compactMap { m in m.itemID.map { ($0, m.id) } }, uniquingKeysWith: { a, _ in a })
        let stored = history.map { message in
            message.itemID.flatMap { existing[$0] }.map(message.withID) ?? message
        }
        let storedIDs = Set(history.compactMap(\.itemID))
        let newest = history.last?.date ?? .distantPast
        messages = stored + messages.filter { message in
            guard let itemID = message.itemID else { return true }
            return !storedIDs.contains(itemID) && message.date > newest
        }
    }

    /// New messages are added at the end; known ones take the new state in place.
    mutating func apply(_ updates: [ChatMessage]) {
        for update in updates where !isBeingDeleted(update) {
            if let index = messages.firstIndex(where: { $0.itemID != nil && $0.itemID == update.itemID }) {
                messages[index] = update.withID(messages[index].id)
            } else {
                var message = update
                message.arrivedLive = !update.isOutgoing
                messages.append(message)
                newMessageCount += 1
            }
        }
    }

    /// A message just written here.
    mutating func append(_ message: ChatMessage) {
        messages.append(message)
        newMessageCount += 1
    }

    /// The engine stored a message written here: it keeps its place and identity. If the stored
    /// copy already arrived separately, that copy goes.
    mutating func resolve(_ id: String, with stored: ChatMessage) {
        messages.removeAll { $0.id != id && $0.itemID == stored.itemID }
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index] = stored.withID(id)
    }

    mutating func markFailed(_ id: String) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].isFailed = true
    }

    /// Removes a message and returns it with its position, so the removal can be undone. A stored
    /// message stays out of reloads and updates until `finishDeleting` or `restore`.
    @discardableResult
    mutating func remove(_ id: String) -> (message: ChatMessage, index: Int)? {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return nil }
        let message = messages.remove(at: index)
        if let itemID = message.itemID { deletingItemIDs.insert(itemID) }
        return (message, index)
    }

    /// The engine confirmed the deletion: its history no longer has the message.
    mutating func finishDeleting(_ itemID: Int64) {
        deletingItemIDs.remove(itemID)
    }

    /// The engine refused the deletion: the message returns to its place.
    mutating func restore(_ message: ChatMessage, at index: Int) {
        if let itemID = message.itemID { deletingItemIDs.remove(itemID) }
        guard !messages.contains(where: { $0.id == message.id }) else { return }
        messages.insert(message, at: min(index, messages.count))
    }

    private func isBeingDeleted(_ message: ChatMessage) -> Bool {
        message.itemID.map(deletingItemIDs.contains) ?? false
    }
}

private extension ChatMessage {
    func withID(_ id: String) -> ChatMessage {
        ChatMessage(id: id, itemID: itemID, isOutgoing: isOutgoing, text: text, date: date, isFailed: isFailed)
    }
}
