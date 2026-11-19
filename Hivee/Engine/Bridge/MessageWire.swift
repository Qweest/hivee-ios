import Foundation

/// A text message as far as rooms need it.
nonisolated struct EngineMessage: Equatable, Sendable {
    let itemID: Int64
    /// The contact the message belongs to; known for event items, nil in a conversation's history.
    var contactID: Int64?
    let isOutgoing: Bool
    let text: String
    let date: Date
    /// The engine gave up sending it. A warning, which the engine keeps retrying, is not a failure.
    let isFailed: Bool
}

/// Commands, replies and events for sending, reading and deleting text messages.
nonisolated enum MessageWire {
    private typealias Object = [String: Any]

    static func sendCommand(contactID: Int64, text: String) throws -> String {
        let message: [Object] = [["msgContent": ["type": "text", "text": text], "mentions": [String: Int64]()]]
        let json = try JSONSerialization.data(withJSONObject: message, options: [.sortedKeys])
        return "/_send @\(contactID) json " + String(decoding: json, as: UTF8.self)
    }

    /// The stored message a send created.
    static func sent(_ reply: EngineReply) throws -> EngineMessage {
        guard reply.name == "newChatItems", let first = try items(in: reply).first else {
            throw EngineFailure.unsupportedResponse
        }
        return first
    }

    static func historyCommand(contactID: Int64, count: Int) -> String {
        "/_get chat @\(contactID) count=\(count)"
    }

    /// The conversation's latest text messages, oldest first.
    static func history(_ reply: EngineReply) throws -> [EngineMessage] {
        guard reply.name == "apiChat", let chat = try object(reply.payload)?["chat"] as? Object,
              let items = chat["chatItems"] as? [Object] else { throw EngineFailure.unsupportedResponse }
        return items.compactMap { message($0, contactID: nil) }
    }

    /// Received items the rooms do not show, still unread, in the conversation's history.
    static func hiddenUnread(inHistory reply: EngineReply) -> [Int64] {
        guard reply.name == "apiChat", let chat = try? object(reply.payload)?["chat"] as? Object,
              let items = chat["chatItems"] as? [Object] else { return [] }
        return items.compactMap(hiddenUnreadID)
    }

    /// Received items the rooms do not show, still unread, that an event carries for the given
    /// profile, per contact.
    static func hiddenUnread(in event: EngineReply, userID: Int64) -> [Int64: [Int64]] {
        guard messageEvents.contains(event.name), let root = try? object(event.payload),
              (root["user"] as? Object)?["userId"] as? Int64 == userID,
              let wrapped = try? wrappers(in: event) else { return [:] }
        var byContact: [Int64: [Int64]] = [:]
        for (item, contactID) in wrapped {
            guard let contactID, let id = hiddenUnreadID(item) else { continue }
            byContact[contactID, default: []].append(id)
        }
        return byContact
    }

    /// The item's ID when it was received, is still unread, and is not a text message a room shows:
    /// a message that could not be decrypted, a skipped-messages notice, a deleted message, or any
    /// other kind. The engine counts it as unread, but nobody can see it to read it.
    private static func hiddenUnreadID(_ item: Object) -> Int64? {
        guard let meta = item["meta"] as? Object, let id = meta["itemId"] as? Int64,
              tagged(meta["itemStatus"])?.tag == "rcvNew", message(item, contactID: nil) == nil else { return nil }
        return id
    }

    /// Events that carry new messages or changes to existing ones.
    static let messageEvents: Set<String> = ["newChatItems", "chatItemsStatusesUpdated", "chatItemUpdated"]

    /// The text messages an event carries for the given profile.
    static func messages(in event: EngineReply, userID: Int64) -> [EngineMessage] {
        guard messageEvents.contains(event.name), let root = try? object(event.payload),
              (root["user"] as? Object)?["userId"] as? Int64 == userID else { return [] }
        return (try? items(in: event)) ?? []
    }

    /// Deletes messages from this device only; the other person keeps them.
    static func deleteCommand(contactID: Int64, itemIDs: [Int64]) -> String {
        "/_delete item @\(contactID) " + itemIDs.map(String.init).joined(separator: ",") + " internal"
    }

    static func validateDeletion(_ reply: EngineReply) throws {
        guard reply.name == "chatItemsDeleted" else { throw EngineFailure.unsupportedResponse }
    }

    // MARK: Unread

    /// Unread messages per contact, from the reply to `ConnectionWire.chatsCommand`. Contacts
    /// without unread messages are left out.
    static func unreadCounts(inChats reply: EngineReply) throws -> [Int64: Int] {
        guard reply.name == "apiChats", let chats = try object(reply.payload)?["chats"] as? [Object] else {
            throw EngineFailure.unsupportedResponse
        }
        var counts: [Int64: Int] = [:]
        for chat in chats {
            guard let contact = tagged(chat["chatInfo"]).flatMap({ $0.tag == "direct" ? $0.body["contact"] as? Object : nil }),
                  let contactID = contact["contactId"] as? Int64,
                  let count = (chat["chatStats"] as? Object)?["unreadCount"] as? Int, count > 0 else { continue }
            counts[contactID] = count
        }
        return counts
    }

    /// Marks the given messages as read.
    static func readCommand(contactID: Int64, itemIDs: [Int64]) -> String {
        "/_read chat items @\(contactID) " + itemIDs.map(String.init).joined(separator: ",")
    }

    static func validateRead(_ reply: EngineReply) throws {
        guard reply.name == "itemsReadForChat" else { throw EngineFailure.unsupportedResponse }
    }

    // MARK: Decoding

    /// Items as the engine wraps them in replies and events: each with its chat and the item.
    private static func items(in reply: EngineReply) throws -> [EngineMessage] {
        try wrappers(in: reply).compactMap { message($0.item, contactID: $0.contactID) }
    }

    /// The items a reply or event carries, each with its contact when it is a direct chat.
    private static func wrappers(in reply: EngineReply) throws -> [(item: Object, contactID: Int64?)] {
        guard let root = try object(reply.payload) else { throw EngineFailure.unsupportedResponse }
        let wrapped = root["chatItems"] as? [Object] ?? (root["chatItem"] as? Object).map { [$0] } ?? []
        return wrapped.compactMap { wrapper in
            guard let item = wrapper["chatItem"] as? Object else { return nil }
            let contact = tagged(wrapper["chatInfo"]).flatMap { $0.tag == "direct" ? $0.body["contact"] as? Object : nil }
            return (item, contact?["contactId"] as? Int64)
        }
    }

    private static func message(_ item: Object, contactID: Int64?) -> EngineMessage? {
        guard let meta = item["meta"] as? Object, let id = meta["itemId"] as? Int64,
              meta["itemDeleted"] == nil || meta["itemDeleted"] is NSNull,
              let content = tagged(item["content"]),
              ["sndMsgContent", "rcvMsgContent"].contains(content.tag),
              let body = content.body["msgContent"] as? Object, body["type"] as? String == "text",
              let text = body["text"] as? String, let date = date(meta["itemTs"]) else { return nil }
        let status = tagged(meta["itemStatus"])?.tag
        return EngineMessage(itemID: id, contactID: contactID, isOutgoing: content.tag == "sndMsgContent",
                             text: text, date: date, isFailed: ["sndError", "sndErrorAuth"].contains(status ?? ""))
    }

    /// A tagged value, encoded either as a single-key object or with a "type" field.
    private static func tagged(_ value: Any?) -> (tag: String, body: Object)? {
        guard let object = value as? Object else { return nil }
        if let type = object["type"] as? String { return (type, object) }
        guard let tag = object.keys.first(where: { $0 != "_owsf" }) else { return nil }
        return (tag, object[tag] as? Object ?? [:])
    }

    private static func date(_ value: Any?) -> Date? {
        guard let string = value as? String else { return nil }
        let precise = ISO8601DateFormatter()
        precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return precise.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }

    private static func object(_ data: Data) throws -> Object? {
        try JSONSerialization.jsonObject(with: data) as? Object
    }
}
