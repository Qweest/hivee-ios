#if os(iOS)
import Combine
import Foundation

/// The engine invitation that belongs to a room. Saved with the room, so reopening the room
/// shows the same link without asking the engine again.
struct RoomInvite: Codable, Equatable {
    let userID: Int64
    let connectionID: Int64
    /// The engine's own link (short link when available), shared wrapped in a Hivee link.
    let engineLink: String

    var shareURL: URL { InviteLink.shareURL(for: engineLink) }
}

struct SavedRoom: Codable {
    let room: Room
    /// Nil until the room is first opened, or after creating it failed.
    var invite: RoomInvite?
}

/// Saved rooms with file protection, and each room's one-to-one engine invitation.
@MainActor
final class RoomService: ObservableObject {
    let rooms: RoomBubbleStore
    /// True after the engine first becomes ready; rooms themselves never wait for the engine.
    @Published private(set) var hasStarted = false
    /// A room whose deletion the engine refused; it is back on Home. Cleared by the alert.
    @Published var deletionFailure: Room?
    private let runtime: EngineRuntime
    private let archive = ProtectedArchive(name: "rooms")
    private var records: [SavedRoom]
    private var needsSave = false
    /// One creation at a time per room, shared by every caller (and by a deletion that races it).
    private var inviteCreations: [UUID: Task<RoomInvite, Error>] = [:]
    private var subscriptions = Set<AnyCancellable>()

    /// How long engine work waits for the engine to become ready before failing.
    private static let engineReadyTimeout: Duration = .seconds(10)

    init(runtime: EngineRuntime) {
        self.runtime = runtime
        records = archive.load(SavedRoom.self) { $0.room.id }
        rooms = RoomBubbleStore(rooms: records.map(\.room))
        runtime.$state.sink { [weak self] state in
            guard let self, case .running = state else { return }
            if !self.hasStarted { self.hasStarted = true }
            // Readiness marks a foreground activation; retry any failed save.
            if self.needsSave { self.save() }
        }.store(in: &subscriptions)
    }

    func addRoom() {
        records.append(SavedRoom(room: rooms.addRoom()))
        save()
    }

    /// The room's saved invite link, if it has one.
    func inviteURL(for id: UUID) -> URL? {
        records.first { $0.room.id == id }?.invite?.shareURL
    }

    /// Returns the room's invite link, asking the engine for a one-time invitation if the room
    /// has none yet. The invitation is saved as soon as it exists, even if the caller has gone.
    func createInvite(for id: UUID) async throws -> URL {
        if let url = inviteURL(for: id) { return url }
        guard records.contains(where: { $0.room.id == id }) else { throw EngineFailure.unavailable }
        let creation = inviteCreations[id] ?? Task {
            defer { inviteCreations[id] = nil }
            let profile = try await readyProfile()
            let invitation = try InviteWire.invitation(
                try await runtime.command(InviteWire.createCommand(userID: profile.userID)))
            let invite = RoomInvite(userID: profile.userID, connectionID: invitation.connectionID,
                                    engineLink: invitation.preferredLink)
            // A room deleted meanwhile does not get it back; its deletion removes the invitation.
            if let index = records.firstIndex(where: { $0.room.id == id }) {
                records[index].invite = invite
                save()
            }
            return invite
        }
        inviteCreations[id] = creation
        return try await creation.value.shareURL
    }

    /// Optimistic: the room's data is deleted and saved at once, and its bubble's removal on
    /// Home is driven separately by navigation. The engine invitation is deleted in the
    /// background; if the engine refuses, the room comes back.
    func deleteRoom(_ id: UUID) {
        guard let index = records.firstIndex(where: { $0.room.id == id }) else { return }
        let record = records.remove(at: index)
        rooms.removeRoom(id)
        save()
        let creation = inviteCreations[id]
        Task {
            var invite = record.invite
            if invite == nil, let creation { invite = try? await creation.value }
            guard let invite else { return }
            do {
                _ = try await readyProfile()
                try InviteWire.validateDeletion(
                    try await runtime.command(InviteWire.deleteCommand(connectionID: invite.connectionID)))
            } catch {
                var restored = record
                restored.invite = invite
                records.insert(restored, at: min(index, records.count))
                rooms.restoreRoom(record.room)
                save()
                deletionFailure = record.room
            }
        }
    }

    /// The active profile once the engine is running, waiting briefly through startup or a
    /// return to the foreground.
    private func readyProfile() async throws -> EngineProfile {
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

    private func save() {
        // The room is already on screen; the write happens in the background. On failure the
        // rooms stay in memory and the next save or activation tries again. Completions arrive
        // in save order, so the latest snapshot decides whether a retry is needed.
        archive.save(records) { [weak self] saved in self?.needsSave = !saved }
    }
}
#endif
