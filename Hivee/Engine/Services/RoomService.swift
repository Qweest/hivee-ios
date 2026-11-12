#if os(iOS)
import Combine
import Foundation

struct SavedRoom: Codable {
    let room: Room
}

/// Local room bubbles, saved with file protection. Rooms have no engine connection.
@MainActor
final class RoomService: ObservableObject {
    let rooms: RoomBubbleStore
    /// True after the engine first becomes ready; rooms themselves never wait for the engine.
    @Published private(set) var hasStarted = false
    private let archive = ProtectedArchive(name: "rooms")
    private var records: [SavedRoom]
    private var needsSave = false
    private var subscriptions = Set<AnyCancellable>()

    init(runtime: EngineRuntime) {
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

    /// Optimistic: the room's data is deleted at once and the save follows in the background.
    /// Its bubble's removal on Home is driven separately by navigation.
    func deleteRoom(_ id: UUID) {
        records.removeAll { $0.room.id == id }
        rooms.removeRoom(id)
        save()
    }

    private func save() {
        // The room is already on screen; the write happens in the background. On failure the
        // rooms stay in memory and the next save or activation tries again. Completions arrive
        // in save order, so the latest snapshot decides whether a retry is needed.
        archive.save(records) { [weak self] saved in self?.needsSave = !saved }
    }
}
#endif
