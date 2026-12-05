#if os(iOS)
import Combine
import Foundation
import ImageIO

/// Each room's messages with its engine contact: loading the latest history when a room opens,
/// following new messages and status changes, and sending, retrying and deleting messages
/// optimistically. Every change shows at once; the engine works in the background.
@MainActor
final class ConversationService: ObservableObject {
    private let runtime: EngineRuntime
    private let rooms: RoomService
    private var subscriptions = Set<AnyCancellable>()
    private var unreadRefresh: Task<Void, Never>?
    private var needsUnreadRefresh = false
    /// Set on each return from the background, after the first read of the counts: the next read
    /// moves rooms whose unread count went up next to Add, since the notification extension
    /// received their messages and the app saw no live event for them.
    private var movesRoomsWithNewMessages = false
    private var hasReadUnread = false
    private var store: ChatRoomStore { rooms.chatRooms }

    /// How many of the latest messages a room shows.
    private static let historyCount = 200

    init(runtime: EngineRuntime, rooms: RoomService) {
        self.runtime = runtime
        self.rooms = rooms
        runtime.events.sink { [weak self] event in self?.receive(event) }.store(in: &subscriptions)
        runtime.$state.sink { [weak self] state in
            guard let self else { return }
            switch state {
            case .suspending, .suspended:
                // Messages may arrive while suspended; the notification extension stores them.
                self.store.markOutdated(self.store.conversations.keys)
            case .running:
                // Readiness marks startup or a return to the foreground: catch up on rooms already
                // opened, in case messages arrived while the app was suspended.
                for id in self.store.conversations.keys { Task { await self.load(id) } }
                if self.hasReadUnread { self.movesRoomsWithNewMessages = true }
                self.refreshUnread()
            default: break
            }
        }.store(in: &subscriptions)
    }

    func actions(for id: UUID) -> MessageActions {
        MessageActions(load: { [weak self] in await self?.load(id) },
                       send: { [weak self] text in self?.send(text, in: id) },
                       retry: { [weak self] message in self?.retry(message, in: id) },
                       delete: { [weak self] message in self?.delete(message, in: id) },
                       clear: { [weak self] in self?.clear(id) },
                       seen: { [weak self] messages in self?.markSeen(messages, in: id) },
                       sendFiles: { [weak self] files in self?.send(files, in: id) ?? [] },
                       download: { [weak self] message in self?.download(message, in: id) },
                       sendPhotos: { [weak self] photos in self?.send(photos, in: id) ?? [] },
                       sendVideos: { [weak self] videos in self?.send(videos, in: id) ?? [] },
                       sendVoice: { [weak self] voice in self?.send(voice, in: id) })
    }

    // MARK: Loading and following

    /// Loads still running, one per room. Opening a room and returning from the background both
    /// ask for one at the same moment (a notification tap does both), and overlapping requests
    /// could land out of order. A call while one runs leads to one more load after it, so loads
    /// never overlap and the last call still gets history from after it was made (a clear's
    /// reload must not take a history fetched before the clear).
    private var loads: [UUID: Task<Void, Never>] = [:]
    private var needsReload: Set<UUID> = []

    func load(_ id: UUID) async {
        if let running = loads[id] {
            needsReload.insert(id)
            return await running.value
        }
        let task = Task {
            repeat {
                needsReload.remove(id)
                await fetchHistory(id)
            } while needsReload.contains(id)
            loads[id] = nil
        }
        loads[id] = task
        await task.value
    }

    private func fetchHistory(_ id: UUID) async {
        // Whether or not it succeeds, the room then shows what it has.
        defer { store.markCurrent(id) }
        guard let contact = rooms.contact(for: id) else { return }
        // A room loading for the first time waits for its history like one catching up, so a
        // message arriving meanwhile can't open the list before the rest is there.
        if store.conversations[id]?.hasLoaded != true { store.markOutdated([id]) }
        // An entry from now on lets new messages merge in while the history loads.
        store.updateConversation(id) { _ in }
        // A room opened as the app comes back waits for the engine instead of failing at once.
        guard (try? await rooms.readyProfile()) != nil,
              let reply = try? await runtime.command(MessageWire.historyCommand(contactID: contact.contactID,
                                                                                count: Self.historyCount)),
              let history = try? MessageWire.history(reply) else { return }
        // Failing quietly keeps what the room already shows; the next opening tries again.
        noteTransfers(history)
        let deleted = MessageWire.deletedItemIDs(inHistory: reply)
        store.updateConversation(id) { $0.load(history.map(Self.chatMessage), deleted: deleted) }
        // Anything seen here that this history still lists as unread is sent to the engine again.
        sendReads(in: id)
        downloadSmallMedia(in: id)
        // Catches hidden items that arrived while nothing was listening, such as during startup.
        let hidden = MessageWire.hiddenUnread(inHistory: reply)
        if !hidden.isEmpty { markHiddenRead([contact.contactID: hidden]) }
    }

    private func receive(_ event: EngineReply) {
        if event.name == "chatItemsDeleted", case .running(let profile) = runtime.state {
            receiveDeletions(MessageWire.deletions(in: event, userID: profile.userID), userID: profile.userID)
            return
        }
        guard MessageWire.messageEvents.contains(event.name), case .running(let profile) = runtime.state else { return }
        let messages = MessageWire.messages(in: event, userID: profile.userID)
        noteTransfers(messages)
        let byRoom = Dictionary(grouping: messages) { message in
            message.contactID.flatMap { rooms.room(forContact: $0, userID: profile.userID) }
        }
        var countsChanged = false
        for (id, messages) in byRoom {
            guard let id else { continue }
            // New messages count as unread, in the open room too, until they are seen.
            if event.name == "newChatItems", messages.contains(where: { !$0.isOutgoing }) { countsChanged = true }
            // A new message, sent or received, brings the room next to Add.
            if event.name == "newChatItems" { rooms.rooms.bringToCenter(id) }
            // Rooms not opened yet load everything when they open.
            guard store.hasConversation(id) else { continue }
            store.updateConversation(id) { $0.apply(messages.map(Self.chatMessage)) }
            downloadSmallMedia(in: id)
        }
        let hidden = MessageWire.hiddenUnread(in: event, userID: profile.userID)
        if !hidden.isEmpty {
            // Re-read once they are marked, so the badge never counts them.
            markHiddenRead(hidden)
        } else if countsChanged {
            refreshUnread()
        }
    }

    /// Messages deleted by the other person (or on another device) leave their room at once. The
    /// engine keeps one still unread counted, so it is marked read, and its notification goes.
    private func receiveDeletions(_ deletions: [EngineDeletion], userID: Int64) {
        guard !deletions.isEmpty else { return }
        for (contactID, deleted) in Dictionary(grouping: deletions, by: \.contactID) {
            guard let id = rooms.room(forContact: contactID, userID: userID) else { continue }
            store.updateConversation(id) { $0.removeDeleted(Set(deleted.map(\.itemID))) }
        }
        onMessagesDeleted(Set(deletions.map(\.itemID)))
        let unread = Dictionary(grouping: deletions.filter(\.wasUnread), by: \.contactID).mapValues { $0.map(\.itemID) }
        if unread.isEmpty { refreshUnread() } else { markHiddenRead(unread) }
    }

    /// Set by the app to remove notifications for messages deleted elsewhere.
    var onMessagesDeleted: (Set<Int64>) -> Void = { _ in }

    // MARK: Transfers in progress

    /// Whether a file, photo or video is still being sent (handed to the engine, or going up to the
    /// file servers) or downloaded (asked for, or coming down). Leaving the app waits for these,
    /// within the time iOS gives, so a transfer started just before usually finishes. A download
    /// asked for before the sender's upload finished counts too, though it may only be waiting.
    @Published private(set) var hasPendingTransfers = false
    /// Files the engine reports as still uploading or downloading, from the latest of their
    /// messages seen.
    private var transferringFileIDs = Set<Int64>() { didSet { updatePendingTransfers() } }
    /// Sends still copying their files or waiting for the engine to store them.
    private var sendsInFlight = 0 { didSet { updatePendingTransfers() } }
    /// Each room's newest text send, which the next one waits for (`send(_:in:)`).
    private var textSends: [UUID: Task<Void, Never>] = [:]

    private func updatePendingTransfers() {
        let pending = !transferringFileIDs.isEmpty || sendsInFlight > 0
        if pending != hasPendingTransfers { hasPendingTransfers = pending }
    }

    private func noteTransfers(_ messages: [EngineMessage]) {
        for message in messages {
            guard let file = message.file else { continue }
            if file.status == .uploading || file.status == .downloading {
                transferringFileIDs.insert(file.fileID)
            } else if transferringFileIDs.contains(file.fileID) {
                transferringFileIDs.remove(file.fileID)
            }
        }
    }

    // MARK: Unread messages

    /// Re-reads every room's unread count from the engine, which keeps them across launches. Calls
    /// while a read is running lead to one more read after it.
    private func refreshUnread() {
        guard unreadRefresh == nil else {
            needsUnreadRefresh = true
            return
        }
        unreadRefresh = Task {
            repeat {
                needsUnreadRefresh = false
                await readUnreadCounts()
            } while needsUnreadRefresh
            unreadRefresh = nil
        }
    }

    private func readUnreadCounts() async {
        guard case .running(let profile) = runtime.state,
              let reply = try? await runtime.command(ConnectionWire.chatsCommand(userID: profile.userID)),
              let counts = try? MessageWire.unreadCounts(inChats: reply) else { return }
        var byRoom: [UUID: Int] = [:]
        for (contactID, count) in counts {
            if let id = rooms.room(forContact: contactID, userID: profile.userID) { byRoom[id, default: 0] += count }
        }
        // Messages seen here that the engine has yet to mark read no longer count, so a count read
        // in between never brings a seen message back.
        for (id, count) in byRoom {
            byRoom[id] = count - (store.conversations[id]?.unconfirmedReads.count ?? 0)
        }
        if movesRoomsWithNewMessages {
            movesRoomsWithNewMessages = false
            for (id, count) in byRoom where count > store.unreadCount(for: id) { rooms.rooms.bringToCenter(id) }
        }
        hasReadUnread = true
        store.setUnreadCounts(byRoom)
    }

    /// Optimistic: the messages are read here at once and the room's count goes down, and the
    /// engine marks them read in the background.
    private func markSeen(_ messages: [ChatMessage], in id: UUID) {
        guard store.hasConversation(id) else { return }
        // Only those still unread here count: a stack is seen as a whole, some of its items may
        // have been read before, and a message can be reported more than once.
        var read: [Int64] = []
        store.updateConversation(id) { read = $0.markRead(Set(messages.filter { !$0.isOutgoing }.compactMap(\.itemID))) }
        guard !read.isEmpty else { return }
        store.setUnread(store.unreadCount(for: id) - read.count, for: id)
        sendReads(in: id)
    }

    /// Tells the engine about every message of the room seen here that it has not marked read
    /// yet, then reads the counts again. A read the engine doesn't take (it is suspending, say)
    /// stays read here and is sent again with the room's next read or load.
    private func sendReads(in id: UUID) {
        guard let contact = rooms.contact(for: id),
              let itemIDs = store.conversations[id]?.unconfirmedReads, !itemIDs.isEmpty else { return }
        Task {
            let reply = try? await runtime.command(MessageWire.readCommand(contactID: contact.contactID, itemIDs: itemIDs.sorted()))
            if let reply, (try? MessageWire.validateRead(reply)) != nil, store.hasConversation(id) {
                store.updateConversation(id) { $0.confirmRead(itemIDs) }
            }
            refreshUnread()
        }
    }

    /// Marks read the received items no room shows, such as a message that could not be
    /// decrypted: nobody can see them, so they would otherwise stay unread for good. Then the
    /// counts are read again.
    private func markHiddenRead(_ itemIDs: [Int64: [Int64]]) {
        Task {
            for (contactID, ids) in itemIDs {
                try? MessageWire.validateRead(try await runtime.command(
                    MessageWire.readCommand(contactID: contactID, itemIDs: ids)))
            }
            refreshUnread()
        }
    }

    // MARK: Sending, retrying, deleting

    /// Optimistic: the message shows at once. One with an `https` link first has that page's
    /// preview read (`LinkPreviewFetcher`), which holds it back for up to the fetcher's time limit:
    /// with a preview it gains its card and goes as a link message, and without one it goes as
    /// plain text. Messages written after it wait for it, so they arrive in the order written.
    /// Deleted meanwhile, it never goes. Leaving the app waits for it, as for a file.
    @discardableResult
    private func send(_ text: String, in id: UUID) -> String? {
        guard let contact = rooms.contact(for: id) else { return nil }
        rooms.rooms.bringToCenter(id)
        let message = ChatMessage.local(text: text)
        store.updateConversation(id) { $0.append(message) }
        let page = MessageLinks.pageToPreview(in: text)
        // Text messages go to the engine in the order they were written: one held back while its
        // page is read holds back the ones written after it.
        let previous = textSends[id]
        sendsInFlight += 1
        textSends[id] = Task {
            defer { sendsInFlight -= 1 }
            var preview: LinkPreview?
            if let page {
                let sent = ContinuousClock.now
                if let fetched = await LinkPreviewFetcher.preview(of: page) {
                    let read = LinkPreview(address: page.absoluteString, title: fetched.title, image: fetched.image,
                                           aspectRatio: fetched.image.map(Self.aspectRatio(of:)) ?? 1)
                    // The card grows into a bubble that has landed, not one still on its way up.
                    try? await Task.sleep(until: sent + SendMotion.landed, clock: .continuous)
                    store.updateConversation(id) { $0.setLinkPreview(read, of: message.id) }
                    preview = read
                }
            }
            await previous?.value
            var wasDeleted = false
            store.updateConversation(id) { wasDeleted = $0.dropCancelledSend(message.id) }
            guard !wasDeleted else { return }
            do {
                let stored = try await deliver(text, with: preview, to: contact.contactID)
                store.updateConversation(id) { $0.resolve(message.id, with: Self.chatMessage(stored)) }
                deleteCancelledSends(in: id)
            } catch {
                store.updateConversation(id) { $0.markFailed(message.id) }
            }
        }
        return message.id
    }

    /// Hands a text message to the engine, as a link message when it has a preview. Only a link
    /// message the engine rejects (one too large with its picture, say) goes as plain text
    /// instead; any other failure may have come after the engine took the message, so it is not
    /// sent a second time.
    private func deliver(_ text: String, with preview: LinkPreview?, to contactID: Int64) async throws -> EngineMessage {
        if let preview {
            do {
                return try MessageWire.sent(try await runtime.command(try MessageWire.sendLinkCommand(
                    contactID: contactID, text: text, address: preview.address, title: preview.title, image: preview.image)))
            } catch EngineFailure.rejected {
                // Sent as text below.
            }
        }
        return try MessageWire.sent(try await runtime.command(try MessageWire.sendCommand(contactID: contactID, text: text)))
    }

    private func retry(_ message: ChatMessage, in id: UUID) {
        if let file = message.file {
            retry(file, of: message, in: id)
            return
        }
        delete(message, in: id)
        send(message.text, in: id)
    }

    // MARK: Files

    /// Optimistic: each file shows at once, ready, while it uploads. The files are copied into the engine's
    /// files folder off the main thread (the picker's copies are only readable briefly, and may be
    /// large), then sent together, one message each. A file that can't be copied, or a send the
    /// engine refuses, marks its messages failed. Each copy's place is kept on its message, so a
    /// failed file can be retried from it. A message being replaced (a retried file) is deleted
    /// once the copies exist, since deleting it deletes the file it was copied from.
    @discardableResult
    private func send(_ files: [PickedFile], in id: UUID, replacing old: ChatMessage? = nil) -> [String] {
        guard !files.isEmpty, let contact = rooms.contact(for: id) else { return [] }
        rooms.rooms.bringToCenter(id)
        let messages = files.map { file in
            ChatMessage.local(file: FileAttachment(name: file.name, size: file.size, state: .ready))
        }
        store.updateConversation(id) { conversation in messages.forEach { conversation.append($0) } }
        sendsInFlight += 1
        Task {
            defer { sendsInFlight -= 1 }
            let copies = await Task.detached { files.map(Self.copyIntoFilesFolder) }.value
            if let old { delete(old, in: id) }
            let sent = zip(messages, copies).compactMap { message, path in path.map { (message, $0) } }
            let folder = Self.filesFolder
            store.updateConversation(id) { conversation in
                for (message, path) in zip(messages, copies) {
                    if let path {
                        conversation.updateFile(of: message.id) { file in
                            file.path = path
                            file.url = folder?.appending(path: path)
                        }
                    } else {
                        conversation.markFailed(message.id)
                    }
                }
            }
            guard !sent.isEmpty else { return }
            do {
                let stored = try MessageWire.sentMessages(try await runtime.command(
                    try MessageWire.sendFilesCommand(contactID: contact.contactID, paths: sent.map(\.1))))
                noteTransfers(stored)
                store.updateConversation(id) { conversation in
                    for ((message, _), stored) in zip(sent, stored) {
                        conversation.resolve(message.id, with: Self.chatMessage(stored))
                    }
                    // Any the engine didn't store failed.
                    sent.dropFirst(stored.count).forEach { conversation.markFailed($0.0.id) }
                }
                deleteCancelledSends(in: id)
            } catch {
                store.updateConversation(id) { conversation in sent.forEach { conversation.markFailed($0.0.id) } }
            }
        }
        return messages.map(\.id)
    }

    /// Sends the failed file again from this device's copy, then removes the failed message.
    /// The copy is duplicated first: deleting the failed message deletes the file it points to.
    private func retry(_ file: FileAttachment, of message: ChatMessage, in id: UUID) {
        guard let path = file.path, let folder = Self.filesFolder else {
            delete(message, in: id)
            return
        }
        // A voice message goes again as one, from a copy of this device's copy.
        if let voice = file.voice {
            send(PickedVoice(url: folder.appending(path: path), duration: voice.duration), in: id, replacing: message)
            return
        }
        // A video goes again as a video, from a copy of this device's copy.
        if let media = file.media, media.kind == .video {
            let video = PickedVideo(url: folder.appending(path: path), preview: media.preview, aspectRatio: media.aspectRatio,
                                    duration: media.duration ?? 0)
            send([video], in: id, replacing: message)
            return
        }
        // A photo goes again as a photo, with its preview.
        if let media = file.media, let data = try? Data(contentsOf: folder.appending(path: path)) {
            delete(message, in: id)
            send([PickedPhoto(data: data, preview: media.preview, aspectRatio: media.aspectRatio)], in: id)
            return
        }
        send([PickedFile(url: folder.appending(path: path), name: file.name, size: file.size)], in: id, replacing: message)
    }

    // MARK: Photos

    /// Optimistic: each photo shows at once, sharp, from its own copy, written straight into a
    /// folder of its own in the engine's files folder (photos are already compressed, so this is
    /// quick). They are sent together, one message each, carrying their previews. A photo that
    /// can't be written, or a send the engine refuses, marks its message failed.
    @discardableResult
    private func send(_ photos: [PickedPhoto], in id: UUID) -> [String] {
        guard !photos.isEmpty, let contact = rooms.contact(for: id), let files = Self.filesFolder else { return [] }
        rooms.rooms.bringToCenter(id)
        let stamp = Self.photoNameFormat.string(from: .now)
        let written = photos.enumerated().map { index, photo in
            let name = photos.count == 1 ? "IMG_\(stamp).jpg" : "IMG_\(stamp)_\(index + 1).jpg"
            let path = "\(UUID().uuidString)/\(name)"
            let url = files.appending(path: path)
            let saved = (try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: false))
                .flatMap { try? photo.data.write(to: url) } != nil
            let media = FileAttachment.Media(kind: .photo, preview: photo.preview, aspectRatio: photo.aspectRatio)
            let message = ChatMessage.local(file: FileAttachment(name: name, size: Int64(photo.data.count), path: path,
                                                                 url: saved ? url : nil, state: .ready, media: media))
            return (message: message, path: saved ? path : nil, preview: photo.preview)
        }
        store.updateConversation(id) { conversation in written.forEach { conversation.append($0.message) } }
        for photo in written where photo.path == nil {
            store.updateConversation(id) { $0.markFailed(photo.message.id) }
        }
        let sent = written.compactMap { photo in photo.path.map { (message: photo.message, path: $0, preview: photo.preview) } }
        if !sent.isEmpty {
            sendsInFlight += 1
            Task {
                defer { sendsInFlight -= 1 }
                do {
                    let stored = try MessageWire.sentMessages(try await runtime.command(
                        try MessageWire.sendPhotosCommand(contactID: contact.contactID,
                                                          photos: sent.map { ($0.path, $0.preview) })))
                    noteTransfers(stored)
                    store.updateConversation(id) { conversation in
                        for (photo, stored) in zip(sent, stored) {
                            conversation.resolve(photo.message.id, with: Self.chatMessage(stored))
                        }
                        sent.dropFirst(stored.count).forEach { conversation.markFailed($0.message.id) }
                    }
                    deleteCancelledSends(in: id)
                } catch {
                    store.updateConversation(id) { conversation in sent.forEach { conversation.markFailed($0.message.id) } }
                }
            }
        }
        return written.map(\.message.id)
    }

    // MARK: Videos

    /// Optimistic: each video shows at once with its frame, while it is moved into a folder of its
    /// own in the engine's files folder off the main thread (videos can be large), then they are
    /// sent together, one message each, carrying their frames and lengths. A video that can't be
    /// moved, or a send the engine refuses, marks its message failed. A message being replaced (a
    /// retried video) is deleted once the copies exist, since deleting it deletes its file.
    @discardableResult
    private func send(_ videos: [PickedVideo], in id: UUID, replacing old: ChatMessage? = nil) -> [String] {
        guard !videos.isEmpty, let contact = rooms.contact(for: id) else { return [] }
        rooms.rooms.bringToCenter(id)
        let stamp = Self.photoNameFormat.string(from: .now)
        let named = videos.enumerated().map { index, video in
            (video: video, name: videos.count == 1 ? "VID_\(stamp).mp4" : "VID_\(stamp)_\(index + 1).mp4")
        }
        let messages = named.map { video, name in
            let size = (try? video.url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
            let media = FileAttachment.Media(kind: .video, preview: video.preview, aspectRatio: video.aspectRatio,
                                             duration: video.duration)
            return ChatMessage.local(file: FileAttachment(name: name, size: size, state: .ready, media: media))
        }
        store.updateConversation(id) { conversation in messages.forEach { conversation.append($0) } }
        // A retried video is a copy of a failed message's file, which stays until that is deleted.
        let copying = old != nil
        sendsInFlight += 1
        Task {
            defer { sendsInFlight -= 1 }
            let paths = await Task.detached {
                named.map { Self.moveIntoFilesFolder($0.video.url, name: $0.name, copying: copying) }
            }.value
            if let old { delete(old, in: id) }
            let folder = Self.filesFolder
            store.updateConversation(id) { conversation in
                for (message, path) in zip(messages, paths) {
                    if let path {
                        conversation.updateFile(of: message.id) { file in
                            file.path = path
                            file.url = folder?.appending(path: path)
                        }
                    } else {
                        conversation.markFailed(message.id)
                    }
                }
            }
            let sent = zip(zip(messages, videos), paths).compactMap { pair, path in
                path.map { (message: pair.0, video: pair.1, path: $0) }
            }
            guard !sent.isEmpty else { return }
            do {
                let stored = try MessageWire.sentMessages(try await runtime.command(
                    try MessageWire.sendVideosCommand(contactID: contact.contactID,
                                                      videos: sent.map { ($0.path, $0.video.preview, $0.video.duration) })))
                noteTransfers(stored)
                store.updateConversation(id) { conversation in
                    for (video, stored) in zip(sent, stored) {
                        conversation.resolve(video.message.id, with: Self.chatMessage(stored))
                    }
                    sent.dropFirst(stored.count).forEach { conversation.markFailed($0.message.id) }
                }
                deleteCancelledSends(in: id)
            } catch {
                store.updateConversation(id) { conversation in sent.forEach { conversation.markFailed($0.message.id) } }
            }
        }
        return messages.map(\.id)
    }

    // MARK: Voice messages

    /// Optimistic: the recording is moved into a folder of its own in the engine's files folder
    /// first, as photos are written there (a quick rename; a retry copies the failed message's
    /// file), so the voice message shows at once from its place there, ready to play, and is sent
    /// with its length. A recording that can't be moved shows as failed, and a send the engine
    /// refuses marks it failed. A retry whose copy can't be made leaves the failed message as it
    /// was; otherwise the failed message is deleted, since deleting it deletes its file.
    @discardableResult
    private func send(_ voice: PickedVoice, in id: UUID, replacing old: ChatMessage? = nil) -> String? {
        guard let contact = rooms.contact(for: id) else { return nil }
        rooms.rooms.bringToCenter(id)
        let name = "voice_\(Self.photoNameFormat.string(from: .now)).m4a"
        let size = (try? voice.url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
        let path = Self.moveIntoFilesFolder(voice.url, name: name, copying: old != nil)
        if path == nil {
            guard old == nil else { return nil }
            try? FileManager.default.removeItem(at: voice.url)
        }
        let message = ChatMessage.local(file: FileAttachment(name: name, size: size, path: path,
                                                             url: path.flatMap { Self.filesFolder?.appending(path: $0) },
                                                             state: .ready, voice: FileAttachment.Voice(duration: voice.duration)))
        store.updateConversation(id) { $0.append(message) }
        if let old { delete(old, in: id) }
        guard let path else {
            store.updateConversation(id) { $0.markFailed(message.id) }
            return message.id
        }
        sendsInFlight += 1
        Task {
            defer { sendsInFlight -= 1 }
            do {
                let stored = try MessageWire.sent(try await runtime.command(
                    try MessageWire.sendVoiceCommand(contactID: contact.contactID, path: path, duration: voice.duration)))
                noteTransfers([stored])
                store.updateConversation(id) { $0.resolve(message.id, with: Self.chatMessage(stored)) }
                deleteCancelledSends(in: id)
            } catch {
                store.updateConversation(id) { $0.markFailed(message.id) }
            }
        }
        return message.id
    }

    /// Puts a file into a folder of its own inside the engine's files folder under the given name,
    /// moving it (a temporary file made for sending) or, when it must stay where it is, copying it,
    /// and returns its path there; nil if it can't be.
    nonisolated private static func moveIntoFilesFolder(_ url: URL, name: String, copying: Bool) -> String? {
        guard let files = try? EngineStorage().files else { return nil }
        let folderName = UUID().uuidString
        let folder = files.appending(path: folderName, directoryHint: .isDirectory)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
            let destination = folder.appending(path: name)
            if copying {
                try FileManager.default.copyItem(at: url, to: destination)
            } else {
                try FileManager.default.moveItem(at: url, to: destination)
            }
            return "\(folderName)/\(name)"
        } catch {
            try? FileManager.default.removeItem(at: folder)
            return nil
        }
    }

    /// Photo, video and voice message names, like the camera's: the moment they were sent.
    private static let photoNameFormat: DateFormatter = {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "yyyyMMdd_HHmmss"
        return format
    }()

    /// Starts downloading the room's photos, videos and voice messages small enough to download on
    /// their own, as they arrive or are loaded. Each is asked for once while the app runs: one the engine refuses (expired or
    /// cancelled) is offered again and waits for a tap, rather than being asked for on every event.
    private func downloadSmallMedia(in id: UUID) {
        guard let messages = store.conversations[id]?.messages else { return }
        for message in messages where message.file?.downloadsOnItsOwn == true {
            guard let fileID = message.file?.fileID, autoDownloaded.insert(fileID).inserted else { continue }
            download(message, in: id)
        }
    }

    /// Files already asked for on their own.
    private var autoDownloaded = Set<Int64>()

    /// Optimistic: the file shows as downloading at once; the engine downloads it when its link
    /// arrives. If the engine refuses, it is offered again.
    private func download(_ message: ChatMessage, in id: UUID) {
        guard let fileID = message.file?.fileID, message.file?.state == .offered else { return }
        store.updateConversation(id) { $0.setFileState(.downloading, of: message.id) }
        Task {
            do {
                let updated = try MessageWire.receivedFile(try await runtime.command(MessageWire.receiveFileCommand(fileID: fileID)))
                noteTransfers([updated])
                store.updateConversation(id) { $0.apply([Self.chatMessage(updated)]) }
            } catch {
                store.updateConversation(id) { $0.setFileState(.offered, of: message.id) }
            }
        }
    }

    /// Copies a picked file into a folder of its own inside the engine's files folder, keeping
    /// its name, and returns its path there; nil if it can't be read or written. The engine names
    /// a sent file after the last part of its path, so the bubble and the other person see the
    /// name that was picked even when a file of that name was sent before.
    nonisolated private static func copyIntoFilesFolder(_ file: PickedFile) -> String? {
        let scoped = file.url.startAccessingSecurityScopedResource()
        defer { if scoped { file.url.stopAccessingSecurityScopedResource() } }
        return moveIntoFilesFolder(file.url, name: file.name, copying: true)
    }

    /// Optimistic: the message goes at once and comes back if the engine refuses. A failed file
    /// the engine never stored has only this app's copy, which goes with it.
    /// Messages deleted while they were still being sent are deleted in the engine once it has
    /// stored them, so they never come back. On this device only, like any deletion here.
    private func deleteCancelledSends(in id: UUID) {
        var itemIDs: [Int64] = []
        store.updateConversation(id) { itemIDs = $0.takeCancelledItemIDs() }
        guard !itemIDs.isEmpty, let contact = rooms.contact(for: id) else { return }
        Task {
            try? MessageWire.validateDeletion(try await runtime.command(
                MessageWire.deleteCommand(contactID: contact.contactID, itemIDs: itemIDs)))
            store.updateConversation(id) { conversation in itemIDs.forEach { conversation.finishDeleting($0) } }
            EngineStorage.removeEmptyFileFolders()
        }
    }

    private func delete(_ message: ChatMessage, in id: UUID) {
        var removed: (message: ChatMessage, index: Int)?
        store.updateConversation(id) { removed = $0.remove(message.id) }
        if let removed { removeUnstoredCopies(of: [removed.message]) }
        guard let removed, let itemID = removed.message.itemID, let contact = rooms.contact(for: id) else { return }
        Task {
            do {
                try MessageWire.validateDeletion(try await runtime.command(
                    MessageWire.deleteCommand(contactID: contact.contactID, itemIDs: [itemID])))
                store.updateConversation(id) { $0.finishDeleting(itemID) }
                // Deleting cancels its transfer, which sends no event of its own.
                if let fileID = removed.message.file?.fileID { transferringFileIDs.remove(fileID) }
                EngineStorage.removeEmptyFileFolders()
            } catch {
                store.updateConversation(id) { $0.restore(removed.message, at: removed.index) }
            }
        }
    }

    /// Optimistic: the room empties at once and its unread count goes, and the engine deletes
    /// every message and file in the background. If it refuses, the messages come back; either
    /// way the room reloads its history and counts afterwards, to match the engine.
    private func clear(_ id: UUID) {
        var removed: [ChatMessage] = []
        store.updateConversation(id) { removed = $0.removeAll() }
        store.setUnread(0, for: id)
        removeUnstoredCopies(of: removed)
        guard removed.contains(where: { $0.itemID != nil }), let contact = rooms.contact(for: id) else {
            store.updateConversation(id) { $0.finishDeleting(removed) }
            return
        }
        Task {
            do {
                try MessageWire.validateClearing(try await runtime.command(MessageWire.clearCommand(contactID: contact.contactID)))
                store.updateConversation(id) { $0.finishDeleting(removed) }
                // Clearing cancels transfers, which send no events of their own.
                transferringFileIDs.subtract(removed.compactMap(\.file?.fileID))
                EngineStorage.removeEmptyFileFolders()
            } catch {
                store.updateConversation(id) { $0.restore(removed) }
            }
            await load(id)
            refreshUnread()
        }
    }

    /// A failed file the engine never stored has only this app's copy, which goes with its message.
    private func removeUnstoredCopies(of messages: [ChatMessage]) {
        guard let folder = Self.filesFolder else { return }
        let urls = messages.compactMap { message in
            message.itemID == nil && message.isFailed ? message.file?.path.map { folder.appending(path: $0) } : nil
        }
        guard !urls.isEmpty else { return }
        Task.detached(priority: .utility) {
            for url in urls { try? FileManager.default.removeItem(at: url) }
            EngineStorage.removeEmptyFileFolders()
        }
    }

    private static func chatMessage(_ message: EngineMessage) -> ChatMessage {
        .stored(itemID: message.itemID, isOutgoing: message.isOutgoing, text: message.text,
                date: message.date, isFailed: message.isFailed,
                file: message.file.map { attachment($0, media: message.media, voiceDuration: message.voiceDuration) },
                linkPreview: message.linkPreview.map {
                    LinkPreview(address: $0.uri, title: $0.title, image: $0.image,
                                aspectRatio: $0.image.map(aspectRatio(of:)) ?? 1)
                },
                isUnread: message.isUnread)
    }

    /// The engine's files folder. Finding it also creates the engine's folders, which can fail
    /// (before the device is first unlocked, say), so only a folder found is kept; a failure is
    /// tried again next time.
    private static var filesFolder: URL? {
        if let foundFilesFolder { return foundFilesFolder }
        foundFilesFolder = try? EngineStorage().files
        return foundFilesFolder
    }

    private static var foundFilesFolder: URL?

    private static func attachment(_ file: EngineFile, media: EngineMedia?, voiceDuration: Int?) -> FileAttachment {
        var state: FileAttachment.State = switch file.status {
        // Ours looks ready while it uploads; only a failure changes it, through the message.
        case .uploading, .uploaded, .uploadFailed, .downloaded: .ready
        case .offered: .offered
        case .downloading: .downloading
        case .unavailable: .unavailable
        }
        let url = file.path.flatMap { path in filesFolder?.appending(path: path) }
        // A copy that was here and is gone (cleaned up, or lost with a reinstall) can't come back:
        // the engine still counts it as received and accepts a download only once.
        if state == .ready, url.map({ !FileManager.default.fileExists(atPath: $0.path) }) ?? true {
            state = .unavailable
        }
        return FileAttachment(fileID: file.fileID, name: file.name, size: file.size, path: file.path, url: url, state: state,
                              media: media.map { FileAttachment.Media(kind: $0.kind == .video ? .video : .photo,
                                                                      preview: $0.preview,
                                                                      aspectRatio: aspectRatio(of: $0.preview),
                                                                      duration: $0.duration) },
                              voice: voiceDuration.map(FileAttachment.Voice.init))
    }

    /// Width over height of an image, read from its header without decoding it; square if unreadable.
    private static func aspectRatio(of image: Data) -> Double {
        guard let source = CGImageSourceCreateWithData(image as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              var width = properties[kCGImagePropertyPixelWidth] as? Double,
              var height = properties[kCGImagePropertyPixelHeight] as? Double, width > 0, height > 0 else { return 1 }
        // Orientations 5 to 8 are turned a quarter, so the picture is the other way round.
        if let orientation = properties[kCGImagePropertyOrientation] as? Int, orientation >= 5 { swap(&width, &height) }
        return width / height
    }
}
#endif
