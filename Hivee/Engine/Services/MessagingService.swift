#if os(iOS)
import Foundation
import Combine

struct SavedRoom: Codable {
    let room: Room
    let userID: Int64
    var connection: EngineConnection?
    var contactID: Int64?
    var incomingLink: String?
}

/// App-owned connection mapping. The engine owns profiles, contacts and message storage.
@MainActor
final class MessagingService: ObservableObject {
    let rooms: RoomBubbleStore
    @Published private(set) var states: [UUID: InvitationPresentation] = [:]
    @Published var error: String?
    @Published var destination: UUID?
    @Published private(set) var ready = false
    @Published private(set) var hasStarted = false
    private let runtime: EngineRuntime
    private let archive: URL
    private var records: [SavedRoom] = []
    private var conversations: [UUID: Conversation] = [:]
    private var subscriptions = Set<AnyCancellable>()
    private var profile: EngineProfile?
    private var busy = Set<UUID>()
    private var openChats = Set<UUID>()
    private var visibleMessages: [UUID: Set<UUID>] = [:]
    private var unreadItems: [UUID: [UUID: Int64]] = [:]
    private var pendingReadItems: [UUID: Set<UUID>] = [:]
    private var markingRead = Set<UUID>()
    private var loadedHistory = Set<UUID>()
    private var readableHistory = Set<UUID>()
    private var firstUnreadMessageIDs: [UUID: UUID] = [:]
    private var historyLoads: [UUID: Task<Void, Never>] = [:]
    private var queuedLinks: [String] = []
    private var processingLinks = false
    private var refreshing = false
    private var needsRefresh = false
    private var reconciliation: Task<Void, Never>?
    private var needsSave = false
    private var attemptedConnections = Set<UUID>()
    private var deletingRooms = Set<UUID>()
    private var chatSnapshotRevision = 0
#if DEBUG
    private var probeStarted = false
#endif

    init(runtime: EngineRuntime) {
        self.runtime = runtime
        archive = URL.applicationSupportDirectory.appending(path: "Hivee/rooms.json")
        do {
            let data = try Data(contentsOf: archive)
            records = try RoomArchiveDecoder.decode(SavedRoom.self, from: data, identity: { $0.room.id })
            // Persist repaired metadata later; engine reconciliation recovers missing contacts.
            needsSave = true
        } catch CocoaError.fileReadNoSuchFile { records = [] }
        catch { records = []; needsSave = true }
        rooms = RoomBubbleStore(rooms: records.map(\.room))
        for record in records {
            states[record.room.id] = record.contactID != nil || record.incomingLink != nil ? .joining
                : record.connection.flatMap { $0.shortLink ?? $0.fullLink }.map { .waiting(InvitationDetails(link: InvitationLink.shareURL(for: $0))) } ?? .creating
        }
        runtime.$state.sink { [weak self] state in self?.runtimeChanged(state) }.store(in: &subscriptions)
        runtime.events.sink { [weak self] event in self?.receive(event) }.store(in: &subscriptions)
    }

    private func runtimeChanged(_ state: EngineRuntime.State) {
        if case let .running(profile) = state {
            self.profile = profile
            ready = true
            hasStarted = true
            if needsSave { _ = save() }
#if DEBUG
            if !probeStarted, ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--messaging-") }) {
                probeStarted = true
                Task { await runMessagingProbe() }
            }
#endif
            reconciliation?.cancel()
            reconciliation = Task { [weak self] in
                guard let self else { return }
                await self.refresh()
                for record in self.records where record.userID == profile.userID
                    && record.connection == nil && record.contactID == nil
                    && (record.incomingLink != nil || self.openChats.contains(record.room.id)) {
                    await self.prepare(record.room.id)
                }
                await self.drainLinks()
                // Reconcile pending joins after reconnects even if an event was missed while suspended.
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(5)) } catch { return }
                    if self.records.contains(where: { ($0.connection != nil || $0.incomingLink != nil)
                        && self.states[$0.room.id] != .connected }) { await self.refresh() }
                }
            }
        } else {
            ready = false
            reconciliation?.cancel(); reconciliation = nil
            loadedHistory.removeAll()
            readableHistory.removeAll()
        }
    }

    func addRoom() {
        guard ready, let profile else { return }
        let room = rooms.addRoom()
        records.append(SavedRoom(room: room, userID: profile.userID))
        states[room.id] = .creating
        _ = save()
    }

    private func prepare(_ id: UUID) async {
        guard ready, !deletingRooms.contains(id), !busy.contains(id), !attemptedConnections.contains(id), let index = records.firstIndex(where: { $0.room.id == id }),
              records[index].connection == nil, records[index].contactID == nil else { return }
        attemptedConnections.insert(id)
        busy.insert(id); defer { busy.remove(id) }
        let record = records[index]
        states[id] = record.incomingLink == nil ? .creating : .joining
        do {
            let reply: EngineReply
            if let link = record.incomingLink {
                if link.hasPrefix("simplex:/invitation#") {
                    reply = try await runtime.command("/_connect \(record.userID) incognito=off \(link)")
                } else {
                    let plan = try await runtime.command("/_connect plan \(record.userID) \(link)")
                    let payload = try MessagingWire.object(plan)
                    guard plan.name == "connectionPlan", let links = payload["connLink"] as? MessagingWire.Object,
                          let full = links["connFullLink"] as? String, full.hasPrefix("simplex:/invitation#") else {
                        throw EngineFailure.invalidInvitation
                    }
                    let details = ((payload["connectionPlan"] as? MessagingWire.Object)?["invitationLink"] as? MessagingWire.Object)?["invitationLinkPlan"] as? MessagingWire.Object
                    if let known = details?["known"] as? MessagingWire.Object, let contact = known["contact"] as? MessagingWire.Object {
                        reply = EngineReply(name: "contactAlreadyExists", payload: Data(try MessagingWire.json(["contact": contact]).utf8))
                    } else {
                        if details?["ownLink"] != nil { throw EngineFailure.invalidInvitation }
                        let short = links["connShortLink"] as? String ?? link
                        reply = try await runtime.command("/_connect \(record.userID) incognito=off \(full) \(short)")
                    }
                }
            } else {
                reply = try await runtime.command("/_connect \(record.userID) incognito=off")
            }
            guard let index = records.firstIndex(where: { $0.room.id == id }) else { return }
            if reply.name == "contactAlreadyExists", let object = try MessagingWire.object(reply)["contact"] as? MessagingWire.Object,
               let contact = MessagingWire.contact(object) {
                // Coalesce an engine-recognized duplicate with the original room.
                if let existing = records.first(where: { $0.userID == record.userID && $0.contactID == contact.contactID && $0.room.id != id }) {
                    records.remove(at: index)
                    rooms.remove(id)
                    states[id] = nil
                    if !deletingRooms.contains(id) { destination = existing.room.id }
                } else {
                    records[index].connection = contact.connection
                    records[index].contactID = contact.contactID
                    apply(contact)
                }
            } else if record.incomingLink != nil {
                guard ["sentConfirmation", "sentInvitation"].contains(reply.name),
                      let connection = try MessagingWire.object(reply)["connection"] as? MessagingWire.Object,
                      let pending = MessagingWire.pending(connection) else { throw EngineFailure.unsupportedResponse }
                records[index].connection = pending
                states[id] = .joining
            } else {
                let invitation = try MessagingWire.invitation(reply)
                records[index].connection = invitation
                states[id] = .waiting(InvitationDetails(link: InvitationLink.shareURL(for: invitation.shortLink ?? invitation.fullLink!)))
            }
            _ = save()
            await refresh()
        } catch {
            states[id] = record.incomingLink == nil ? .creating : .failed
        }
    }

    func openURL(_ url: URL) {
        do {
            let link = try InvitationLink.engineLink(from: url)
            if let existing = records.first(where: { $0.incomingLink == link || ($0.connection?.fullLink == link || $0.connection?.shortLink == link) }) {
                if !deletingRooms.contains(existing.room.id) { destination = existing.room.id }
                return
            }
            if !queuedLinks.contains(link) { queuedLinks.append(link) }
            Task { await drainLinks() }
        } catch { self.error = InvitationPresentation.joinFailureMessage }
    }

    private func drainLinks() async {
        guard ready, let profile, !processingLinks else { return }
        processingLinks = true; defer { processingLinks = false }
        while ready, !queuedLinks.isEmpty {
            let link = queuedLinks.removeFirst()
            if let existing = records.first(where: { $0.incomingLink == link || ($0.connection?.fullLink == link || $0.connection?.shortLink == link) }) {
                if !deletingRooms.contains(existing.room.id) { destination = existing.room.id }
                continue
            }
            let room = rooms.addRoom()
            records.append(SavedRoom(room: room, userID: profile.userID, incomingLink: link))
            states[room.id] = .joining
            destination = room.id
            _ = save()
            await prepare(room.id)
        }
    }

    func conversation(_ id: UUID) -> Conversation {
        if let existing = conversations[id] { return existing }
        let result = Conversation(); conversations[id] = result
        result.sendMessage = { [weak self] text in
            guard let self, self.ready, !self.deletingRooms.contains(id), let record = self.records.first(where: { $0.room.id == id }),
                  let contactID = record.contactID, self.states[id] == .connected else { throw EngineFailure.unavailable }
            let reply = try await self.runtime.command(MessagingWire.sendCommand(text: text, contactID: contactID))
            guard reply.name == "newChatItems", let items = try MessagingWire.object(reply)["chatItems"] as? [MessagingWire.Object],
                  let item = items.first?["chatItem"] as? MessagingWire.Object, let message = MessagingWire.message(item) else {
                throw EngineFailure.unsupportedResponse
            }
            return Self.presentation(message)
        }
        return result
    }

    func openRoom(_ id: UUID) async {
        guard !deletingRooms.contains(id), records.contains(where: { $0.room.id == id }) else { return }
        openChats.insert(id)
        await prepare(id)
        markVisibleMessages(id)
    }

    func loadHistory(_ id: UUID) async {
        guard !deletingRooms.contains(id) else { return }
        // Opening a room must also await a fetch already started by a contact update.
        if let pending = historyLoads[id] {
            await pending.value
            return
        }
        guard ready, !loadedHistory.contains(id), let record = records.first(where: { $0.room.id == id }),
              let contactID = record.contactID else { return }
        let conversation = conversation(id)
        loadedHistory.insert(id)
        let pending = Task {
            do {
                let reply = try await runtime.command("/_get chat @\(contactID) count=1000")
                try Task.checkCancellation()
                guard reply.name == "apiChat", let chat = try MessagingWire.object(reply)["chat"] as? MessagingWire.Object,
                      let items = chat["chatItems"] as? [MessagingWire.Object] else { throw EngineFailure.unsupportedResponse }
                let messages = items.compactMap(MessagingWire.message)
                let loadedIDs = Set(messages.map(\.itemID))
                var unread = unreadItems[id, default: [:]].filter { !loadedIDs.contains($0.value) }
                for item in messages where item.isUnread { unread[Self.presentation(item).id] = item.itemID }
                unreadItems[id] = unread
                firstUnreadMessageIDs[id] = messages.filter(\.isUnread).min {
                    if $0.timestamp != $1.timestamp { return $0.timestamp < $1.timestamp }
                    return $0.itemID < $1.itemID
                }.map(Self.presentation)?.id
                conversation.load(messages.map(Self.presentation))
                readableHistory.insert(id)
                markVisibleMessages(id)
            } catch {
                // Retain messages and this attempt marker. Reopening the chat allows another attempt.
            }
        }
        historyLoads[id] = pending
        await pending.value
        historyLoads[id] = nil
    }

    func firstUnreadMessageID(_ id: UUID) -> UUID? { firstUnreadMessageIDs[id] }

    func closeChat(_ id: UUID) {
        openChats.remove(id)
        visibleMessages[id] = nil
        loadedHistory.remove(id)
        readableHistory.remove(id)
        firstUnreadMessageIDs[id] = nil
    }

    func setVisibleMessages(_ ids: Set<UUID>, roomID: UUID) {
        visibleMessages[roomID] = ids
        markVisibleMessages(roomID)
    }

    private func markVisibleMessages(_ id: UUID) {
        guard ready, openChats.contains(id), readableHistory.contains(id), !deletingRooms.contains(id) else { return }
        let knownUnread = unreadItems[id, default: [:]]
        let pending = pendingReadItems[id, default: []]
        let newlyRead = visibleMessages[id, default: []].filter { knownUnread[$0] != nil && !pending.contains($0) }
        guard !newlyRead.isEmpty else { return }
        pendingReadItems[id, default: []].formUnion(newlyRead)
        rooms.setUnreadCount(rooms.unreadCounts[id, default: 0] - newlyRead.count, for: id)
        chatSnapshotRevision += 1
        guard markingRead.insert(id).inserted else { return }
        Task {
            // Coalesce visibility changes from the same UI update without a timer.
            await Task.yield()
            await flushReadItems(id)
        }
    }

    private func flushReadItems(_ id: UUID) async {
        while let batch = pendingReadItems[id], !batch.isEmpty {
            do {
                guard ready, !deletingRooms.contains(id),
                      let contactID = records.first(where: { $0.room.id == id })?.contactID else {
                    throw EngineFailure.unavailable
                }
                let itemIDs = batch.compactMap { unreadItems[id]?[$0] }.sorted()
                if !itemIDs.isEmpty {
                    let reply = try await runtime.command(MessagingWire.readItemsCommand(itemIDs, contactID: contactID))
                    guard reply.name == "itemsReadForChat" else { throw EngineFailure.unsupportedResponse }
                }
                for messageID in batch { unreadItems[id]?[messageID] = nil }
                pendingReadItems[id]?.subtract(batch)
            } catch {
                if records.contains(where: { $0.room.id == id }) {
                    let restore = pendingReadItems[id]?.count ?? 0
                    rooms.setUnreadCount(rooms.unreadCounts[id, default: 0] + restore, for: id)
                }
                pendingReadItems[id] = nil
                break
            }
        }
        pendingReadItems[id] = nil
        markingRead.remove(id)
        chatSnapshotRevision += 1
        await refresh()
    }

    func deleteRoom(_ id: UUID) {
        guard !deletingRooms.contains(id),
              let index = rooms.rooms.firstIndex(where: { $0.id == id }) else { return }
        deletingRooms.insert(id)
        chatSnapshotRevision += 1
        historyLoads.removeValue(forKey: id)?.cancel()
        closeChat(id)
        if destination == id { destination = nil }
        rooms.remove(id)
        // Keep the saved mapping and conversation until the engine confirms deletion.
        // Their presence also prevents refresh from recovering another bubble for this contact.
        Task {
            defer { deletingRooms.remove(id) }
            do { try await finishDeletingRoom(id) }
            catch {
                if let record = records.first(where: { $0.room.id == id }) {
                    rooms.restore(record.room, at: index)
                }
            }
        }
    }

    private func finishDeletingRoom(_ id: UUID) async throws {
        // Preparation can still be creating the engine invitation when Delete is selected.
        // Wait for its mapping before removing the corresponding engine connection.
        while busy.contains(id) {
            try await Task.sleep(for: .milliseconds(50))
        }
        guard let record = records.first(where: { $0.room.id == id }) else { return }
        busy.insert(id)
        defer { busy.remove(id) }
        if let contactID = record.contactID {
            guard ready, profile?.userID == record.userID else { throw EngineFailure.unavailable }
            let reply = try await runtime.command("/_delete @\(contactID) full notify=off")
            guard reply.name == "contactDeleted" else { throw EngineFailure.unsupportedResponse }
        } else if let connection = record.connection {
            guard ready, profile?.userID == record.userID else { throw EngineFailure.unavailable }
            let reply = try await runtime.command("/_delete :\(connection.connectionID)")
            guard reply.name == "contactConnectionDeleted" else { throw EngineFailure.unsupportedResponse }
        }
        chatSnapshotRevision += 1
        conversations[id] = nil
        unreadItems[id] = nil
        rooms.setUnreadCount(0, for: id)
        states[id] = nil
        attemptedConnections.remove(id)
        records.removeAll { $0.room.id == id }
        _ = save()
    }

    private func receive(_ event: EngineReply) {
        guard let payload = try? MessagingWire.object(event),
              let user = payload["user"] as? MessagingWire.Object, user["userId"] as? Int64 == profile?.userID else { return }
        if let object = payload["contact"] as? MessagingWire.Object, let contact = MessagingWire.contact(object) { apply(contact) }
        if ["contactConnecting", "contactConnected", "contactSndReady", "contactUpdated", "contactDisabled"].contains(event.name) {
            Task { await refresh() }
        }
        if let items = payload["chatItems"] as? [MessagingWire.Object] {
            var contacts: [Int64: EngineContact] = [:]
            var batches: [Int64: [EngineTextItem]] = [:]
            for item in items {
                guard let info = item["chatInfo"] as? MessagingWire.Object,
                      let direct = info["direct"] as? MessagingWire.Object, let object = direct["contact"] as? MessagingWire.Object,
                      let contact = MessagingWire.contact(object), let body = item["chatItem"] as? MessagingWire.Object,
                      let message = MessagingWire.message(body) else { continue }
                contacts[contact.contactID] = contact
                batches[contact.contactID, default: []].append(message)
            }
            for (contactID, batch) in batches {
                if let contact = contacts[contactID] { apply(contact) }
                if let record = records.first(where: { $0.userID == profile?.userID && $0.contactID == contactID }) {
                    for item in batch {
                        let messageID = Self.presentation(item).id
                        unreadItems[record.room.id, default: [:]][messageID] = item.isUnread ? item.itemID : nil
                    }
                    conversation(record.room.id).receive(batch.map(Self.presentation))
                    markVisibleMessages(record.room.id)
                }
            }
            // Read authoritative engine counts instead of incrementing for possibly repeated events.
            Task { await refresh() }
        }
    }

    private func apply(_ contact: EngineContact) {
        guard let profile else { return }
        guard let index = records.firstIndex(where: { record in
            record.userID == profile.userID && (record.contactID == contact.contactID ||
                (record.connection?.connectionID == contact.connection.connectionID && record.connection?.agentID == contact.connection.agentID))
        }) else { return }
        let id = records[index].room.id
        if records[index].contactID != contact.contactID {
            records[index].contactID = contact.contactID
            _ = save()
        }
        states[id] = contact.ready ? .connected : .joining
        if contact.ready, openChats.contains(id) {
            Task {
                guard openChats.contains(id) else { return }
                await loadHistory(id)
            }
        }
    }

    private func refresh() async {
        guard ready, let profile else { return }
        if refreshing { needsRefresh = true; return }
        refreshing = true
        let snapshotRevision = chatSnapshotRevision
        defer {
            refreshing = false
            if needsRefresh { needsRefresh = false; Task { await refresh() } }
        }
        do {
            let reply = try await runtime.command("/_get chats \(profile.userID) pcc=on")
            // Ignore snapshots taken before a deletion or read-state change.
            guard snapshotRevision == chatSnapshotRevision else { needsRefresh = true; return }
            guard reply.name == "apiChats", let chats = try MessagingWire.object(reply)["chats"] as? [MessagingWire.Object] else {
                throw EngineFailure.unsupportedResponse
            }
            var contacts = Set<Int64>()
            for chat in chats {
                guard let info = chat["chatInfo"] as? MessagingWire.Object else { continue }
                if let direct = info["direct"] as? MessagingWire.Object, let object = direct["contact"] as? MessagingWire.Object,
                   let contact = MessagingWire.contact(object) {
                    contacts.insert(contact.contactID)
                    // Recover engine contacts if metadata was never written, without losing engine history.
                    if !records.contains(where: { $0.userID == profile.userID && ($0.contactID == contact.contactID || $0.connection?.connectionID == contact.connection.connectionID) }), busy.isEmpty {
                        let room = Room.random(excludingNames: Set(rooms.rooms.map(\.name)))
                        rooms.insert(room)
                        records.append(SavedRoom(room: room, userID: profile.userID, connection: contact.connection, contactID: contact.contactID))
                        _ = save()
                    }
                    apply(contact)
                    if let record = records.first(where: { $0.userID == profile.userID && $0.contactID == contact.contactID }),
                       !markingRead.contains(record.room.id) {
                        let count = MessagingWire.unreadCount(chat)
                        if rooms.unreadCounts[record.room.id, default: 0] != count {
                            rooms.setUnreadCount(count, for: record.room.id)
                            markVisibleMessages(record.room.id)
                        }
                    }
                }
            }
            for record in records where record.userID == profile.userID {
                if let contact = record.contactID, !contacts.contains(contact) {
                    states[record.room.id] = .failed
                }
            }
        } catch {
            // Keep established conversations visible during transient network/lifecycle failures.
            for record in records where states[record.room.id] != .connected && record.contactID != nil {
                states[record.room.id] = .failed
            }
        }
    }

    @discardableResult private func save() -> Bool {
        needsSave = true
        do {
            try FileManager.default.createDirectory(at: archive.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(records).write(to: archive, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            needsSave = false
            return true
        } catch {
            // Keep in-memory details; retry on the next mutation or foreground activation.
            return false
        }
    }

    private static func presentation(_ item: EngineTextItem) -> ChatMessage {
        let value = UInt64(bitPattern: item.itemID)
        let id = UUID(uuidString: String(format: "20000000-0000-0000-%04llx-%012llx", value >> 48, value & 0xffffffffffff))!
        return ChatMessage(id: id, sender: item.outgoing ? .local : .partner, text: item.text,
            engineItemID: item.itemID, timestamp: item.timestamp, storedAt: item.storedAt)
    }
}
#endif
