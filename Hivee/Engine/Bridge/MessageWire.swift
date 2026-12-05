import Foundation

/// A file sent in a message, as far as rooms need it.
nonisolated struct EngineFile: Equatable, Sendable {
    enum Status: Equatable, Sendable {
        /// Ours, still going up to the file servers.
        case uploading
        /// Ours, on the file servers for the other person to download.
        case uploaded
        /// Ours, and the engine gave up uploading it.
        case uploadFailed
        /// Theirs, offered but not asked for.
        case offered
        /// Theirs, asked for: waiting for its link or downloading.
        case downloading
        /// Theirs, on this device.
        case downloaded
        /// Theirs, and it can no longer be downloaded (cancelled, failed or expired).
        case unavailable
    }

    let fileID: Int64
    let name: String
    let size: Int64
    /// Where it is in the engine's files folder, once there is a copy on this device.
    let path: String?
    let status: Status
}

/// A photo or video sent as media: shown from a small preview carried in the message itself, while
/// the full file goes through the file servers like any file.
nonisolated struct EngineMedia: Equatable, Sendable {
    enum Kind: Equatable, Sendable { case photo, video }

    let kind: Kind
    /// The preview's image bytes (JPEG or PNG), decoded from the message's data URI. For a video,
    /// a frame from it.
    let preview: Data
    /// A video's length in whole seconds; nil for a photo.
    var duration: Int? = nil
}

/// What a link message says about its link, put there by the sender's app: the receiving side
/// never asks the site. None of it is checked, so it can describe another page than the link's.
nonisolated struct EngineLinkPreview: Equatable, Sendable {
    /// The address the preview claims to be of.
    let uri: String
    let title: String
    let description: String
    /// A small picture's bytes (JPEG or PNG), decoded from the message's data URI, if it has one.
    let image: Data?
}

/// A text, file or media message as far as rooms need it.
/// A message deleted elsewhere: by the other person, or by this profile on another device.
nonisolated struct EngineDeletion: Equatable, Sendable {
    let contactID: Int64
    let itemID: Int64
    /// It was still unread here, so the engine keeps counting it until it is marked read.
    let wasUnread: Bool
}

nonisolated struct EngineMessage: Equatable, Sendable {
    let itemID: Int64
    /// The contact the message belongs to; known for event items, nil in a conversation's history.
    var contactID: Int64?
    let isOutgoing: Bool
    let text: String
    let date: Date
    /// The engine gave up sending it. A warning, which the engine keeps retrying, is not a failure.
    let isFailed: Bool
    /// Set for a file or media message, whose text is not shown.
    var file: EngineFile?
    /// Set for a photo, along with its file.
    var media: EngineMedia?
    /// A voice message's length in whole seconds, along with its audio file.
    var voiceDuration: Int?
    /// Set for a link message, whose text is shown with it.
    var linkPreview: EngineLinkPreview?
    /// Received and not yet read on this device: what the engine counts as unread.
    var isUnread = false
}

/// Commands, replies and events for sending, reading and deleting text messages.
nonisolated enum MessageWire {
    private typealias Object = EngineJSON.Object

    static func sendCommand(contactID: Int64, text: String) throws -> String {
        let message: [Object] = [["msgContent": ["type": "text", "text": text], "mentions": [String: Int64]()]]
        let json = try JSONSerialization.data(withJSONObject: message, options: [.sortedKeys])
        return "/_send @\(contactID) json " + String(decoding: json, as: UTF8.self)
    }

    /// Sends a text message with a preview of a link in it, as SimpleX's own apps send one: the
    /// page's address and title, and a small picture inline as a data URI (empty without one).
    /// The description is left empty.
    static func sendLinkCommand(contactID: Int64, text: String, address: String, title: String, image: Data?) throws -> String {
        let preview: Object = ["uri": address, "title": title, "description": "",
                               "image": image.map { previewPrefix + $0.base64EncodedString() } ?? ""]
        let message: [Object] = [["msgContent": ["type": "link", "text": text, "preview": preview],
                                  "mentions": [String: Int64]()]]
        let json = try JSONSerialization.data(withJSONObject: message, options: [.sortedKeys])
        return "/_send @\(contactID) json " + String(decoding: json, as: UTF8.self)
    }

    /// The stored message a send created.
    static func sent(_ reply: EngineReply) throws -> EngineMessage {
        guard let first = try sentMessages(reply).first else { throw EngineFailure.unsupportedResponse }
        return first
    }

    /// The stored messages a send created, in the order they were sent.
    static func sentMessages(_ reply: EngineReply) throws -> [EngineMessage] {
        guard reply.name == "newChatItems" else { throw EngineFailure.unsupportedResponse }
        let messages = try items(in: reply)
        guard !messages.isEmpty else { throw EngineFailure.unsupportedResponse }
        return messages
    }

    /// Sends files already in the engine's files folder, one message each, in one command.
    static func sendFilesCommand(contactID: Int64, paths: [String]) throws -> String {
        let messages: [Object] = paths.map { path in
            ["fileSource": ["filePath": path], "msgContent": ["type": "file", "text": ""], "mentions": [String: Int64]()]
        }
        let json = try JSONSerialization.data(withJSONObject: messages, options: [.sortedKeys])
        return "/_send @\(contactID) json " + String(decoding: json, as: UTF8.self)
    }

    /// Sends photos already in the engine's files folder, one message each, in one command. Each
    /// carries its preview inline as a data URI, so it shows before the photo downloads.
    static func sendPhotosCommand(contactID: Int64, photos: [(path: String, preview: Data)]) throws -> String {
        try sendMediaCommand(contactID: contactID, messages: photos.map { photo in
            (photo.path, ["type": "image", "text": "", "image": previewPrefix + photo.preview.base64EncodedString()])
        })
    }

    /// Sends videos already in the engine's files folder, like photos, each with a frame as its
    /// preview and its length in whole seconds.
    static func sendVideosCommand(contactID: Int64, videos: [(path: String, preview: Data, duration: Int)]) throws -> String {
        try sendMediaCommand(contactID: contactID, messages: videos.map { video in
            (video.path, ["type": "video", "text": "", "image": previewPrefix + video.preview.base64EncodedString(),
                          "duration": video.duration])
        })
    }

    /// Sends a voice message already in the engine's files folder: the audio as its file and its
    /// length in whole seconds, as SimpleX's own apps send one.
    static func sendVoiceCommand(contactID: Int64, path: String, duration: Int) throws -> String {
        try sendMediaCommand(contactID: contactID, messages: [(path, ["type": "voice", "text": "", "duration": duration])])
    }

    private static func sendMediaCommand(contactID: Int64, messages: [(path: String, content: Object)]) throws -> String {
        let messages: [Object] = messages.map { message in
            ["fileSource": ["filePath": message.path], "msgContent": message.content, "mentions": [String: Int64]()]
        }
        let json = try JSONSerialization.data(withJSONObject: messages, options: [.sortedKeys])
        return "/_send @\(contactID) json " + String(decoding: json, as: UTF8.self)
    }

    /// How a preview's data URI starts. Other apps may use another image type; any is read.
    static let previewPrefix = "data:image/jpg;base64,"

    /// Asks for an offered file. The engine downloads it into the files folder as soon as its
    /// link arrives, which can be after the upload finishes. Files on file servers this device does
    /// not use are allowed, since the other person's app picks the servers; they are stored
    /// unencrypted, so the system can open them.
    static func receiveFileCommand(fileID: Int64) -> String {
        "/freceive \(fileID) approved_relays=on encrypt=off"
    }

    /// The file's message, updated, from the reply to `receiveFileCommand`.
    static func receivedFile(_ reply: EngineReply) throws -> EngineMessage {
        guard reply.name == "rcvFileAccepted", let first = try items(in: reply).first else {
            throw EngineFailure.unsupportedResponse
        }
        return first
    }

    static func historyCommand(contactID: Int64, count: Int) -> String {
        "/_get chat @\(contactID) count=\(count)"
    }

    /// The conversation's latest text messages, oldest first.
    static func history(_ reply: EngineReply) throws -> [EngineMessage] {
        guard reply.name == "apiChat", let chat = try EngineJSON.object(reply.payload)?["chat"] as? Object,
              let items = chat["chatItems"] as? [Object] else { throw EngineFailure.unsupportedResponse }
        return items.compactMap { message($0, contactID: nil) }
    }

    /// Items the history still lists although they were deleted: the engine marks a message the
    /// other person deletes rather than removing it, and the rooms don't show it.
    static func deletedItemIDs(inHistory reply: EngineReply) -> Set<Int64> {
        guard reply.name == "apiChat", let chat = try? EngineJSON.object(reply.payload)?["chat"] as? Object,
              let items = chat["chatItems"] as? [Object] else { return [] }
        return Set(items.compactMap { item in
            guard let meta = item["meta"] as? Object, let id = meta["itemId"] as? Int64,
                  let deleted = meta["itemDeleted"], !(deleted is NSNull) else { return nil }
            return id
        })
    }

    /// Messages deleted elsewhere, from a `chatItemsDeleted` event for the given profile.
    static func deletions(in event: EngineReply, userID: Int64) -> [EngineDeletion] {
        guard event.name == "chatItemsDeleted", let root = try? EngineJSON.object(event.payload),
              (root["user"] as? Object)?["userId"] as? Int64 == userID,
              let list = root["chatItemDeletions"] as? [Object] else { return [] }
        return list.compactMap { deletion in
            guard let wrapper = deletion["deletedChatItem"] as? Object, let item = wrapper["chatItem"] as? Object,
                  let meta = item["meta"] as? Object, let itemID = meta["itemId"] as? Int64,
                  let contact = EngineJSON.tagged(wrapper["chatInfo"]).flatMap({ $0.tag == "direct" ? $0.body["contact"] as? Object : nil }),
                  let contactID = contact["contactId"] as? Int64 else { return nil }
            return EngineDeletion(contactID: contactID, itemID: itemID,
                                  wasUnread: EngineJSON.tagged(meta["itemStatus"])?.tag == "rcvNew")
        }
    }

    /// Received items the rooms do not show, still unread, in the conversation's history.
    static func hiddenUnread(inHistory reply: EngineReply) -> [Int64] {
        guard reply.name == "apiChat", let chat = try? EngineJSON.object(reply.payload)?["chat"] as? Object,
              let items = chat["chatItems"] as? [Object] else { return [] }
        return items.compactMap(hiddenUnreadID)
    }

    /// Received items the rooms do not show, still unread, that an event carries for the given
    /// profile, per contact.
    static func hiddenUnread(in event: EngineReply, userID: Int64) -> [Int64: [Int64]] {
        guard messageEvents.contains(event.name), let root = try? EngineJSON.object(event.payload),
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
              EngineJSON.tagged(meta["itemStatus"])?.tag == "rcvNew", message(item, contactID: nil) == nil else { return nil }
        return id
    }

    /// Events that carry new messages or changes to existing ones.
    static let messageEvents: Set<String> = [
        "newChatItems", "chatItemsStatusesUpdated", "chatItemUpdated",
        // A file's progress: each carries its message with the file's new status.
        "sndFileCompleteXFTP", "sndFileError", "sndFileWarning", "sndFileRcvCancelled",
        "rcvFileAccepted", "rcvFileStart", "rcvFileComplete", "rcvFileError", "rcvFileWarning", "rcvFileSndCancelled",
    ]

    /// The text messages an event carries for the given profile.
    static func messages(in event: EngineReply, userID: Int64) -> [EngineMessage] {
        guard messageEvents.contains(event.name), let root = try? EngineJSON.object(event.payload),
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

    /// Deletes every message with a contact, and their files, from this device only; the contact
    /// stays and the other person keeps their copy.
    static func clearCommand(contactID: Int64) -> String {
        "/_clear chat @\(contactID)"
    }

    static func validateClearing(_ reply: EngineReply) throws {
        guard reply.name == "chatCleared" else { throw EngineFailure.unsupportedResponse }
    }

    // MARK: Unread

    /// Unread messages per contact, from the reply to `ConnectionWire.chatsCommand`. Contacts
    /// without unread messages are left out.
    static func unreadCounts(inChats reply: EngineReply) throws -> [Int64: Int] {
        guard reply.name == "apiChats", let chats = try EngineJSON.object(reply.payload)?["chats"] as? [Object] else {
            throw EngineFailure.unsupportedResponse
        }
        var counts: [Int64: Int] = [:]
        for chat in chats {
            guard let contact = EngineJSON.tagged(chat["chatInfo"]).flatMap({ $0.tag == "direct" ? $0.body["contact"] as? Object : nil }),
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
        guard let root = try EngineJSON.object(reply.payload) else { throw EngineFailure.unsupportedResponse }
        let wrapped = root["chatItems"] as? [Object]
            ?? ((root["chatItem"] ?? root["chatItem_"]) as? Object).map { [$0] } ?? []
        return wrapped.compactMap { wrapper in
            guard let item = wrapper["chatItem"] as? Object else { return nil }
            let contact = EngineJSON.tagged(wrapper["chatInfo"]).flatMap { $0.tag == "direct" ? $0.body["contact"] as? Object : nil }
            return (item, contact?["contactId"] as? Int64)
        }
    }

    private static func message(_ item: Object, contactID: Int64?) -> EngineMessage? {
        guard let meta = item["meta"] as? Object, let id = meta["itemId"] as? Int64,
              meta["itemDeleted"] == nil || meta["itemDeleted"] is NSNull,
              let content = EngineJSON.tagged(item["content"]),
              ["sndMsgContent", "rcvMsgContent"].contains(content.tag),
              let body = content.body["msgContent"] as? Object, let type = body["type"] as? String,
              let text = body["text"] as? String, let date = date(meta["itemTs"]) else { return nil }
        let file: EngineFile?
        var media: EngineMedia?
        var voiceDuration: Int?
        var linkPreview: EngineLinkPreview?
        switch type {
        case "text": file = nil
        case "link":
            // A text message with a preview; one whose preview can't be read is still its text.
            file = nil
            linkPreview = Self.linkPreview(body["preview"])
        case "file":
            guard let parsed = Self.file(item["file"]) else { return nil }
            file = parsed
        case "image":
            guard let parsed = Self.file(item["file"]), let preview = Self.preview(body["image"]) else { return nil }
            file = parsed
            media = EngineMedia(kind: .photo, preview: preview)
        case "video":
            guard let parsed = Self.file(item["file"]), let preview = Self.preview(body["image"]),
                  let duration = body["duration"] as? Int else { return nil }
            file = parsed
            media = EngineMedia(kind: .video, preview: preview, duration: duration)
        case "voice":
            guard let parsed = Self.file(item["file"]), let duration = body["duration"] as? Int else { return nil }
            file = parsed
            voiceDuration = duration
        default: return nil
        }
        let status = EngineJSON.tagged(meta["itemStatus"])?.tag
        return EngineMessage(itemID: id, contactID: contactID, isOutgoing: content.tag == "sndMsgContent",
                             text: text, date: date,
                             isFailed: ["sndError", "sndErrorAuth"].contains(status ?? "") || file?.status == .uploadFailed,
                             file: file, media: media, voiceDuration: voiceDuration, linkPreview: linkPreview,
                             isUnread: status == "rcvNew")
    }

    private static func linkPreview(_ value: Any?) -> EngineLinkPreview? {
        guard let preview = value as? Object, let uri = preview["uri"] as? String else { return nil }
        return EngineLinkPreview(uri: uri, title: preview["title"] as? String ?? "",
                                 description: preview["description"] as? String ?? "",
                                 image: Self.preview(preview["image"]))
    }

    /// The image bytes of a data URI such as `data:image/jpg;base64,…`.
    private static func preview(_ value: Any?) -> Data? {
        guard let uri = value as? String, uri.hasPrefix("data:image/"),
              let comma = uri.firstIndex(of: ",") else { return nil }
        return Data(base64Encoded: String(uri[uri.index(after: comma)...]))
    }

    private static func file(_ value: Any?) -> EngineFile? {
        guard let file = value as? Object, let id = file["fileId"] as? Int64, let name = file["fileName"] as? String,
              let size = file["fileSize"] as? Int64, let status = EngineJSON.tagged(file["fileStatus"])?.tag else { return nil }
        let mapped: EngineFile.Status = switch status {
        case "sndStored", "sndTransfer", "sndWarning": .uploading
        case "sndComplete": .uploaded
        case "sndError", "sndCancelled", "invalid": .uploadFailed
        case "rcvInvitation": .offered
        case "rcvAccepted", "rcvTransfer", "rcvWarning": .downloading
        case "rcvComplete": .downloaded
        default: .unavailable
        }
        let path = (file["fileSource"] as? Object)?["filePath"] as? String
        return EngineFile(fileID: id, name: name, size: size, path: path, status: mapped)
    }


    private static func date(_ value: Any?) -> Date? {
        guard let string = value as? String else { return nil }
        let precise = ISO8601DateFormatter()
        precise.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return precise.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }

}
