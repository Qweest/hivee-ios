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

    private func save() {
        // On failure the rooms stay in memory; the next save or activation tries again.
        needsSave = !archive.save(records)
    }
}
#endif
