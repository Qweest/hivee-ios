import Foundation

/// A file in a message, as the room shows it.
struct FileAttachment: Equatable, Sendable {
    enum State: Equatable, Sendable {
        /// Ours, from the moment it is picked, whether it is still uploading, sent or failed (the
        /// message says when it failed); theirs and on this device.
        case ready
        /// Theirs, not downloaded yet: tapping downloads it.
        case offered
        /// Theirs, asked for: waiting for the upload to finish, or downloading.
        case downloading
        /// Not on this device and can't be: theirs that can no longer be downloaded (expired,
        /// failed or cancelled), or a copy that was here and is gone.
        case unavailable
    }

    /// A photo or video shown as itself rather than as a file row.
    struct Media: Equatable, Sendable {
        enum Kind: Equatable, Sendable {
            case photo
            case video

            /// Media up to this size downloads on its own when it arrives; larger media waits for a
            /// tap. Each kind has its own limit. Every photo Hivee sends fits under the photo one: a
            /// detailed 2048-pixel photo at Hivee's quality measured 1.34 MB. The video one fits
            /// short clips at Hivee's 720p.
            var autoDownloadLimit: Int64 {
                switch self {
                case .photo: 2_097_152
                case .video: 10_485_760
                }
            }
        }

        let kind: Kind
        /// A small image of it (a frame, for a video), shown blurred until the full one is on this
        /// device.
        let preview: Data
        /// Width over height, from the preview, so its bubble has its final size from the start.
        let aspectRatio: Double
        /// A video's length in whole seconds; nil for a photo.
        var duration: Int? = nil
    }

    /// A voice message: an audio recording played in its bubble.
    struct Voice: Equatable, Sendable {
        /// Its length in whole seconds.
        let duration: Int

        /// Voice messages download on their own up to this size, which covers the longest one
        /// (five minutes, about 1.2 MB at the quality SimpleX's apps and Hivee record).
        static let autoDownloadLimit: Int64 = 5_242_880
    }

    /// The engine's id for the file; nil while it is only on screen.
    var fileID: Int64?
    let name: String
    let size: Int64
    /// Its name in the engine's files folder, once there is a copy on this device.
    var path: String?
    /// Where the copy on this device is, for opening and sharing it.
    var url: URL?
    var state: State
    /// Set for a photo; nil for any other file.
    var media: Media? = nil
    /// Set for a voice message; nil for any other file.
    var voice: Voice? = nil

    /// Downloads on its own when it arrives, being media or a voice message small enough.
    var downloadsOnItsOwn: Bool {
        guard state == .offered else { return false }
        if voice != nil { return size <= Voice.autoDownloadLimit }
        guard let media else { return false }
        return size <= media.kind.autoDownloadLimit
    }

    /// Can be opened: its copy on this device is complete.
    var canOpen: Bool { state == .ready && url != nil }
}

/// What a message says about a link in it, as its sender's app described the page: shown as a card
/// under the text. A received one came with its message, and nothing is asked of the site; for a
/// message sent here, this device reads the page once, as it is sent.
struct LinkPreview: Equatable, Sendable {
    /// The address the sender's app says this describes, used only when the text has no link.
    let address: String
    let title: String
    /// A small picture of the page, if the message has one.
    var image: Data? = nil
    /// The picture's width over height, so the card has its final size from the start.
    var aspectRatio: Double = 1
}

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
    /// Set for a file message; its text is not shown.
    var file: FileAttachment?
    /// Set for a text message that came with a preview of its link.
    var linkPreview: LinkPreview?
    /// From the other person and not yet read on this device. Such a message is never simply
    /// there: it waits until it comes into view, pops in, and counts as read then. The room opens
    /// at the first one.
    var isUnread = false

    /// A message just written here, before the engine has stored it.
    static func local(text: String, date: Date = .now) -> ChatMessage {
        ChatMessage(id: "local-\(UUID().uuidString)", itemID: nil, isOutgoing: true, text: text, date: date, isFailed: false)
    }

    /// A file just picked here, before the engine has stored its message.
    static func local(file: FileAttachment, date: Date = .now) -> ChatMessage {
        ChatMessage(id: "local-\(UUID().uuidString)", itemID: nil, isOutgoing: true, text: "", date: date,
                    isFailed: false, file: file)
    }

    /// A message the engine has stored.
    static func stored(itemID: Int64, isOutgoing: Bool, text: String, date: Date, isFailed: Bool = false,
                       file: FileAttachment? = nil, linkPreview: LinkPreview? = nil, isUnread: Bool = false) -> ChatMessage {
        ChatMessage(id: "item-\(itemID)", itemID: itemID, isOutgoing: isOutgoing, text: text, date: date, isFailed: isFailed,
                    file: file, linkPreview: linkPreview, isUnread: isUnread)
    }
}

/// A room's messages, oldest first, combining what the engine stored with what was just written
/// here. Each message appears once, keeps its identity on screen, and keeps its place.
struct Conversation: Equatable, Sendable {
    private(set) var messages: [ChatMessage] = []
    /// Goes up for each message sent here or arriving live, so the room can bring genuinely new
    /// messages into view without reacting to reloads. A reload counts only for unread messages
    /// from the other person newer than everything shown before it: those arrived while the app was
    /// in the background (read then by the notification extension) and arrive as if live.
    private(set) var newMessageCount = 0
    /// Whether history has loaded once; the first load is what the room opens with, never new.
    private(set) var hasLoaded = false
    /// Messages seen here that the engine has not marked read yet, as far as is known. They stay
    /// read here whatever a reload or an update says, no longer count as unread, and are sent to
    /// the engine again until it has them.
    private(set) var unconfirmedReads: Set<Int64> = []
    /// Messages deleted here while still being sent. When the engine stores one, it is deleted
    /// there too instead of coming back.
    private var cancelledSends: Set<String> = []
    /// Stored copies of cancelled sends, waiting to be deleted in the engine.
    private var cancelledItemIDs: [Int64] = []
    /// Cancelled sends that were dropped before reaching the engine (`dropCancelledSend`): if one
    /// comes back because clearing was refused, it shows as failed, since nothing will send it.
    private var neverSent: Set<String> = []
    /// Stored messages deleted here whose deletion the engine has not confirmed yet. Reloads and
    /// updates leave them out, so a deleted message never comes back while the engine catches up.
    private(set) var deletingItemIDs: Set<Int64> = []

    init(messages: [ChatMessage] = []) {
        self.messages = messages
    }

    /// Replaces the stored part with freshly loaded history. Messages still only on screen (being
    /// sent, or failed before the engine stored them), and any newer than the history, which
    /// arrived while it loaded, stay at the end.
    mutating func load(_ history: [ChatMessage], deleted: Set<Int64> = []) {
        let history = history.filter { !isBeingDeleted($0) }
        let existing = Dictionary(messages.compactMap { m in m.itemID.map { ($0, m) } }, uniquingKeysWith: { a, _ in a })
        let shownNewest = messages.filter { $0.itemID != nil }.map(\.date).max() ?? .distantPast
        let catchesUp = hasLoaded
        hasLoaded = true
        // Read here, still unread in this history: the engine has yet to be told, or to act on it.
        var stillUnconfirmed: Set<Int64> = []
        let stored = history.map { message in
            if let known = message.itemID.flatMap({ existing[$0] }) {
                var reloaded = message.withID(known.id)
                // Seen here stays read: a history asked for before the read reached the engine
                // would otherwise make it unread again, with the "New" pill on the next visit.
                if !known.isUnread, reloaded.isUnread {
                    reloaded.isUnread = false
                    if let itemID = reloaded.itemID { stillUnconfirmed.insert(itemID) }
                }
                return reloaded
            }
            if catchesUp, !message.isOutgoing, message.isUnread, message.date > shownNewest { newMessageCount += 1 }
            return message
        }
        let storedIDs = Set(history.compactMap(\.itemID))
        let newest = history.last?.date ?? .distantPast
        messages = stored + messages.filter { message in
            guard let itemID = message.itemID else { return true }
            return !storedIDs.contains(itemID) && !deleted.contains(itemID) && message.date > newest
        }
        // A read the history has no word on yet (its message arrived while it loaded) is kept too;
        // any other is confirmed, or its message is gone.
        let kept = Set(messages.compactMap(\.itemID)).subtracting(storedIDs)
        unconfirmedReads = stillUnconfirmed.union(unconfirmedReads.intersection(kept))
    }

    /// Messages deleted elsewhere leave the conversation.
    mutating func removeDeleted(_ itemIDs: Set<Int64>) {
        messages.removeAll { $0.itemID.map(itemIDs.contains) == true }
        unconfirmedReads.subtract(itemIDs)
    }

    /// New messages are added at the end; known ones take the new state in place.
    mutating func apply(_ updates: [ChatMessage]) {
        for update in updates where !isBeingDeleted(update) {
            if let index = messages.firstIndex(where: { $0.itemID != nil && $0.itemID == update.itemID }) {
                var updated = update.withID(messages[index].id)
                // Seen here stays read: an update made before the read reached the engine (a
                // download's progress, say) still says unread.
                if !messages[index].isUnread { updated.isUnread = false }
                messages[index] = updated
            } else {
                messages.append(update)
                newMessageCount += 1
            }
        }
    }

    /// Messages seen here count as read at once, whatever the engine says until it has been told.
    /// Returns the ones that were still unread: those are what the engine needs telling about and
    /// what comes off the room's unread count, however often a message is reported as seen.
    @discardableResult
    mutating func markRead(_ itemIDs: Set<Int64>) -> [Int64] {
        var read: [Int64] = []
        for index in messages.indices where messages[index].isUnread {
            guard let itemID = messages[index].itemID, itemIDs.contains(itemID) else { continue }
            messages[index].isUnread = false
            read.append(itemID)
        }
        unconfirmedReads.formUnion(read)
        return read
    }

    /// The engine has marked these read.
    mutating func confirmRead(_ itemIDs: Set<Int64>) {
        unconfirmedReads.subtract(itemIDs)
    }

    /// A message just written here.
    mutating func append(_ message: ChatMessage) {
        messages.append(message)
        newMessageCount += 1
    }

    /// The engine stored a message written here: it keeps its place and identity. If the stored
    /// copy already arrived separately, that copy goes.
    mutating func resolve(_ id: String, with stored: ChatMessage) {
        if cancelledSends.remove(id) != nil, let itemID = stored.itemID {
            // Deleted while sending: it stays gone and is deleted in the engine (`takeCancelledItemIDs`).
            deletingItemIDs.insert(itemID)
            cancelledItemIDs.append(itemID)
            messages.removeAll { $0.itemID == itemID }
            return
        }
        messages.removeAll { $0.id != id && $0.itemID == stored.itemID }
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index] = stored.withID(id)
    }

    mutating func markFailed(_ id: String) {
        cancelledSends.remove(id)
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].isFailed = true
    }

    /// The preview of its link was read: a message written here gains its card.
    mutating func setLinkPreview(_ preview: LinkPreview, of id: String) {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return }
        messages[index].linkPreview = preview
    }

    /// Whether a message written here was deleted before it was handed to the engine, as while
    /// its link's preview was read. It then never goes, so there is nothing to delete later.
    mutating func dropCancelledSend(_ id: String) -> Bool {
        guard cancelledSends.remove(id) != nil else { return false }
        neverSent.insert(id)
        return true
    }

    /// Changes the file of the message with the given id, if it has one.
    mutating func updateFile(of id: String, _ change: (inout FileAttachment) -> Void) {
        guard let index = messages.firstIndex(where: { $0.id == id }), messages[index].file != nil else { return }
        change(&messages[index].file!)
    }

    /// Sets the file state of the message with the given id, if it has a file.
    mutating func setFileState(_ state: FileAttachment.State, of id: String) {
        guard let index = messages.firstIndex(where: { $0.id == id }), messages[index].file != nil else { return }
        messages[index].file?.state = state
    }

    /// Removes a message and returns it with its position, so the removal can be undone. A stored
    /// message stays out of reloads and updates until `finishDeleting` or `restore`.
    @discardableResult
    mutating func remove(_ id: String) -> (message: ChatMessage, index: Int)? {
        guard let index = messages.firstIndex(where: { $0.id == id }) else { return nil }
        let message = messages.remove(at: index)
        if let itemID = message.itemID {
            deletingItemIDs.insert(itemID)
            unconfirmedReads.remove(itemID)
        }
        if message.itemID == nil, !message.isFailed { cancelledSends.insert(message.id) }
        return (message, index)
    }

    /// Stored copies of sends deleted while sending, for the engine to delete; each is returned once.
    mutating func takeCancelledItemIDs() -> [Int64] {
        defer { cancelledItemIDs = [] }
        return cancelledItemIDs
    }

    /// The engine confirmed the deletion: its history no longer has the message.
    mutating func finishDeleting(_ itemID: Int64) {
        deletingItemIDs.remove(itemID)
    }

    /// Removes every message and returns them, so the clearing can be undone. Stored ones stay out
    /// of reloads and updates until `finishDeleting` or `restore`.
    mutating func removeAll() -> [ChatMessage] {
        let removed = messages
        messages = []
        unconfirmedReads = []
        deletingItemIDs.formUnion(removed.compactMap(\.itemID))
        cancelledSends.formUnion(removed.filter { $0.itemID == nil && !$0.isFailed }.map(\.id))
        return removed
    }

    /// The engine confirmed clearing: its history no longer has these messages.
    mutating func finishDeleting(_ removed: [ChatMessage]) {
        deletingItemIDs.subtract(removed.compactMap(\.itemID))
        neverSent.subtract(removed.map(\.id))
    }

    /// The engine refused clearing: the messages return before any that arrived meanwhile.
    mutating func restore(_ removed: [ChatMessage]) {
        deletingItemIDs.subtract(removed.compactMap(\.itemID))
        cancelledSends.subtract(removed.map(\.id))
        let shown = Set(messages.map(\.id))
        messages = removed.filter { !shown.contains($0.id) }.map { message in
            guard neverSent.remove(message.id) != nil else { return message }
            var failed = message
            failed.isFailed = true
            return failed
        } + messages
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
        ChatMessage(id: id, itemID: itemID, isOutgoing: isOutgoing, text: text, date: date, isFailed: isFailed, file: file,
                    linkPreview: linkPreview, isUnread: isUnread)
    }
}
