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

    init(messages: [ChatMessage] = []) {
        self.messages = messages
    }

    /// Replaces the stored part with freshly loaded history. Messages still only on screen (being
    /// sent, or failed before the engine stored them), and any newer than the history, which
    /// arrived while it loaded, stay at the end.
    mutating func load(_ history: [ChatMessage]) {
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
        for update in updates {
            if let index = messages.firstIndex(where: { $0.itemID != nil && $0.itemID == update.itemID }) {
                messages[index] = update.withID(messages[index].id)
            } else {
                messages.append(update)
            }
        }
    }

    mutating func append(_ message: ChatMessage) {
        messages.append(message)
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

    /// Removes a message and returns it with its position, so the removal can be undone.
    @discardableResult
    mutating func remove(_ id: String) -> (message: ChatMessage, index: Int)? {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return nil }
        return (messages.remove(at: index), index)
    }

    mutating func restore(_ message: ChatMessage, at index: Int) {
        guard !messages.contains(where: { $0.id == message.id }) else { return }
        messages.insert(message, at: min(index, messages.count))
    }
}

private extension ChatMessage {
    func withID(_ id: String) -> ChatMessage {
        ChatMessage(id: id, itemID: itemID, isOutgoing: isOutgoing, text: text, date: date, isFailed: isFailed)
    }
}
