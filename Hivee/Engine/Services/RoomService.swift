#if os(iOS)
import Combine
import Foundation

/// A room's one-to-one engine connection, saved with the room.
struct RoomConnection: Codable, Equatable {
    enum Stage: String, Codable {
        /// The creator's invite is waiting to be used.
        case invited
        /// Someone used the invite, or this device joined someone: the handshake is running.
        case connecting
        case ready
        /// The other person deleted the room. It stays until this side deletes it too.
        case left
    }

    let userID: Int64
    /// The pending connection id; the contact that grows from it keeps the same id.
    let connectionID: Int64
    var contactID: Int64?
    /// The creator's shared link, or the link this device joined with, so opening the same
    /// link again finds this room.
    let link: String
    /// True on the side that created the invite.
    let isCreator: Bool
    var stage: Stage
}

struct SavedRoom: Codable {
    var room: Room
    /// Nil until the creator first opens the room, or after creating the invite failed.
    var connection: RoomConnection?
    /// Where the room's bubble sits on Home, so the field opens as it was left.
    var cell: HoneycombCell?
}

/// Saved rooms with file protection, and each room's one-to-one engine connection: creating
/// and deleting invites, joining from invite links, and following the handshake.
@MainActor
final class RoomService: ObservableObject {
    let rooms: RoomBubbleStore
    let chatRooms = ChatRoomStore()
    /// True after the engine first becomes ready; rooms themselves never wait for the engine.
    @Published private(set) var hasStarted = false
    private let runtime: EngineRuntime
    private let archive = ProtectedArchive(url: SharedContainer.savedRooms)
    private var records: [SavedRoom]
    private var needsSave = false
    /// A save waiting for edits to pause, so typing a name does not write every room per letter.
    private var pendingSave: Task<Void, Never>?
    /// A write is queued for the end of this turn of the main thread, so changes made together
    /// (a new room's place and its record, a deletion and the moves it releases) are written once.
    private var saveScheduled = false
    private static let editSaveDelay: Duration = .milliseconds(600)
    /// One engine connection being made at a time per room (an invite or a join), shared by
    /// every caller and by a deletion that races it.
    private var connecting: [UUID: Task<RoomConnection?, Never>] = [:]
    /// Links being joined right now, so opening one twice does not make two rooms.
    private var joiningLinks: [String: UUID] = [:]
    private var subscriptions = Set<AnyCancellable>()
    /// Set by the app to remove a deleted room's notifications, so its messages don't stay on screen.
    var onRoomDeleted: (UUID) -> Void = { _ in }

    /// How long engine work waits for the engine to become ready before failing.
    private static let engineReadyTimeout: Duration = .seconds(10)

    init(runtime: EngineRuntime) {
        self.runtime = runtime
        records = archive.load(SavedRoom.self) { $0.room.id }
        rooms = RoomBubbleStore(rooms: records.map(\.room),
                                savedCells: Dictionary(records.compactMap { record in record.cell.map { (record.room.id, $0) } },
                                                       uniquingKeysWith: { first, _ in first }))
        for record in records { publish(record) }
        // Rooms that move later, such as the chain closing a deleted room's gap, save their new cells.
        rooms.onLayoutChange = { [weak self] in self?.save() }
        runtime.$state.sink { [weak self] state in
            guard let self, case .running(let profile) = state else { return }
            if !self.hasStarted { self.hasStarted = true }
            // Readiness marks startup or a return to the foreground: retry any failed save and
            // catch up on connection changes missed while suspended.
            if self.needsSave { self.save() }
            Task { await self.catchUp(userID: profile.userID) }
        }.store(in: &subscriptions)
        runtime.events.sink { [weak self] event in self?.receive(event) }.store(in: &subscriptions)
    }

    func addRoom() {
        records.append(SavedRoom(room: rooms.addRoom()))
        save()
    }

    /// A new name, emoji or color for a room, shown at once and saved in the background once
    /// edits pause (a name is typed letter by letter). Local only: the other person's room keeps
    /// its own.
    func updateRoom(_ room: Room) {
        guard let index = records.firstIndex(where: { $0.room.id == room.id }), records[index].room != room else { return }
        records[index].room = room
        rooms.updateRoom(room)
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: Self.editSaveDelay)
            guard !Task.isCancelled else { return }
            self?.write()
        }
    }

    /// Writes an edit still waiting for its pause, or a write queued this turn, as the app leaves
    /// the screen.
    func saveNow() {
        guard pendingSave != nil || saveScheduled else { return }
        write()
    }

    // MARK: Creating invites

    /// Asks the engine for the room's one-time invite if it has no connection yet. Failure is
    /// reported as an invite problem, which navigation shows only while the room is open.
    func prepareInvite(for id: UUID) async {
        guard let record = records.first(where: { $0.room.id == id }), record.connection == nil else { return }
        let creation = connecting[id] ?? Task {
            defer { connecting[id] = nil }
            do {
                let profile = try await readyProfile()
                let invitation = try InviteWire.invitation(
                    try await runtime.command(InviteWire.createCommand(userID: profile.userID)))
                let connection = RoomConnection(userID: profile.userID, connectionID: invitation.connectionID,
                                                link: invitation.preferredLink, isCreator: true, stage: .invited)
                // A room deleted meanwhile does not get it back; its deletion removes the invite.
                update(id) { $0.connection = connection }
                return connection
            } catch {
                chatRooms.report(.invite, for: record.room)
                return nil
            }
        }
        connecting[id] = creation
        _ = await creation.value
    }

    // MARK: Joining

    /// Opens an invite link: an existing room for the same link opens again; otherwise a new
    /// room appears and opens at once, and joins in the background. If joining fails, the room
    /// is removed and a problem is reported.
    func openInviteLink(_ url: URL) {
        guard let link = InviteLink.engineLink(from: url) else { return }
        if let existing = joiningLinks[link] ?? records.first(where: { $0.connection?.link == link })?.room.id {
            chatRooms.roomToOpen = existing
            return
        }
        let room = rooms.addRoom()
        joiningLinks[link] = room.id
        records.append(SavedRoom(room: room))
        save()
        chatRooms.setState(.connecting, for: room.id)
        chatRooms.roomToOpen = room.id
        connecting[room.id] = Task {
            defer {
                connecting[room.id] = nil
                joiningLinks[link] = nil
            }
            do {
                let profile = try await readyProfile()
                var full = link, short: String?
                if ConnectionWire.needsPlan(link) {
                    switch try ConnectionWire.plan(
                        try await runtime.command(ConnectionWire.planCommand(userID: profile.userID, link: link))) {
                    case .connect(let fullLink, let shortLink):
                        (full, short) = (fullLink, shortLink ?? link)
                    case .ownLink, .known:
                        // Already this device's room, or already joined: no second room.
                        throw EngineFailure.invalidLink
                    }
                }
                let connectionID = try ConnectionWire.joinedConnectionID(try await runtime.command(
                    ConnectionWire.connectCommand(userID: profile.userID, fullLink: full, shortLink: short)))
                let connection = RoomConnection(userID: profile.userID, connectionID: connectionID,
                                                link: link, isCreator: false, stage: .connecting)
                update(room.id) { $0.connection = connection }
                return connection
            } catch {
                guard let index = records.firstIndex(where: { $0.room.id == room.id }) else { return nil }
                records.remove(at: index)
                rooms.removeRoom(room.id)
                chatRooms.clear(room.id)
                save()
                chatRooms.report(.join, for: room)
                return nil
            }
        }
    }

    // MARK: Following the handshake

    private func receive(_ event: EngineReply) {
        guard case .running(let profile) = runtime.state else { return }
        if let contact = ConnectionWire.contact(in: event, userID: profile.userID) { apply(contact, userID: profile.userID) }
        if ConnectionWire.connectionEvents.contains(event.name) {
            Task { await catchUp(userID: profile.userID) }
        }
    }

    /// Re-reads every contact, so changes missed while the app was suspended still arrive,
    /// including the other person deleting a ready room.
    private func catchUp(userID: Int64) async {
        guard records.contains(where: { $0.connection.map { $0.stage != .left } ?? false }),
              let reply = try? await runtime.command(ConnectionWire.chatsCommand(userID: userID)),
              let contacts = try? ConnectionWire.contacts(inChats: reply) else { return }
        for contact in contacts { apply(contact, userID: userID) }
    }

    /// Moves a room forward when its connection becomes a contact or the contact becomes ready,
    /// and marks it left when the other person deleted it.
    private func apply(_ contact: EngineContact, userID: Int64) {
        guard let record = records.first(where: {
            guard let connection = $0.connection, connection.userID == userID else { return false }
            return connection.contactID == contact.contactID || connection.connectionID == contact.connectionID
        }), let connection = record.connection, connection.stage != .left else { return }
        if contact.isDeletedByContact {
            update(record.room.id) {
                $0.connection?.contactID = contact.contactID
                $0.connection?.stage = .left
            }
            return
        }
        guard connection.stage != .ready else { return }
        update(record.room.id) {
            $0.connection?.contactID = contact.contactID
            $0.connection?.stage = contact.isReady ? .ready : .connecting
        }
    }

    // MARK: Deleting

    /// Optimistic: the room's data is deleted and saved at once, and its bubble's removal on
    /// Home is driven separately by navigation. Its engine connection is deleted in the
    /// background, telling the other person if the room is ready; if the engine refuses, the
    /// room comes back and a problem is reported.
    func deleteRoom(_ id: UUID) {
        guard let index = records.firstIndex(where: { $0.room.id == id }) else { return }
        let record = records.remove(at: index)
        rooms.removeRoom(id)
        chatRooms.clear(id)
        onRoomDeleted(id)
        save()
        let pending = connecting[id]
        Task {
            var connection = record.connection
            if connection == nil, let pending { connection = await pending.value }
            guard let connection else { return }
            do {
                _ = try await readyProfile()
                if let contactID = connection.contactID {
                    // Only a ready room tells the other person; the engine could not deliver it
                    // earlier, and a room they already left has no one to tell.
                    let command = ConnectionWire.deleteContactCommand(contactID: contactID,
                                                                       notify: connection.stage == .ready)
                    try ConnectionWire.validateContactDeletion(try await runtime.command(command))
                    EngineStorage.removeEmptyFileFolders()
                } else {
                    try InviteWire.validateDeletion(
                        try await runtime.command(InviteWire.deleteCommand(connectionID: connection.connectionID)))
                }
            } catch {
                var restored = record
                restored.connection = connection
                records.insert(restored, at: min(index, records.count))
                rooms.restoreRoom(record.room)
                publish(restored)
                save()
                chatRooms.report(.delete, for: record.room)
            }
        }
    }

    // MARK: Contacts for messaging

    /// The engine contact behind a ready room, or one the other person left.
    func contact(for id: UUID) -> (userID: Int64, contactID: Int64)? {
        guard let connection = records.first(where: { $0.room.id == id })?.connection,
              [.ready, .left].contains(connection.stage), let contactID = connection.contactID else { return nil }
        return (connection.userID, contactID)
    }

    func room(forContact contactID: Int64, userID: Int64) -> UUID? {
        records.first { $0.connection?.userID == userID && $0.connection?.contactID == contactID }?.room.id
    }

    // MARK: Support

    /// Changes a saved room, publishes its new state and saves, if the room still exists.
    private func update(_ id: UUID, _ change: (inout SavedRoom) -> Void) {
        guard let index = records.firstIndex(where: { $0.room.id == id }) else { return }
        change(&records[index])
        publish(records[index])
        save()
    }

    private func publish(_ record: SavedRoom) {
        let state: RoomConnectionState
        switch record.connection?.stage {
        case nil: state = .creatingInvite
        case .invited: state = .invite(InviteLink.shareURL(for: record.connection!.link))
        case .connecting: state = .connecting
        case .ready: state = .ready
        case .left: state = .left
        }
        chatRooms.setState(state, for: record.room.id)
    }

    /// The active profile once the engine is running, waiting briefly through startup or a
    /// return to the foreground.
    /// The active profile once the engine runs, waiting for it up to `engineReadyTimeout`.
    func readyProfile() async throws -> EngineProfile {
        if case .running(let profile) = runtime.state { return profile }
        let states = runtime.$state.values
        return try await withThrowingTaskGroup(of: EngineProfile.self) { group in
            group.addTask { @MainActor in
                for await state in states {
                    if case .running(let profile) = state { return profile }
                }
                throw EngineFailure.unavailable
            }
            group.addTask {
                try await Task.sleep(for: Self.engineReadyTimeout)
                throw EngineFailure.unavailable
            }
            defer { group.cancelAll() }
            guard let profile = try await group.next() else { throw EngineFailure.unavailable }
            return profile
        }
    }

    /// Saves at the end of this turn of the main thread, once for everything changed in it.
    private func save() {
        guard !saveScheduled else { return }
        saveScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self, saveScheduled else { return }
            write()
        }
    }

    private func write() {
        saveScheduled = false
        pendingSave?.cancel()
        pendingSave = nil
        let cells = rooms.cellsForSaving
        for index in records.indices { records[index].cell = cells[records[index].room.id] }
        // The room is already on screen; the write happens in the background. On failure the
        // rooms stay in memory and the next save or activation tries again. Completions arrive
        // in save order, so the latest snapshot decides whether a retry is needed.
        archive.save(records) { [weak self] saved in self?.needsSave = !saved }
    }
}
#endif
