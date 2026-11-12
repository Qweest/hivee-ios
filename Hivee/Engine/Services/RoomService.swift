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
    @Published private(set) var ready = false
    @Published private(set) var hasStarted = false
    private let archive = ProtectedArchive(name: "rooms")
    private var records: [SavedRoom]
    private var needsSave = false
    private var subscriptions = Set<AnyCancellable>()

    init(runtime: EngineRuntime) {
        records = archive.load(SavedRoom.self) { $0.room.id }
        rooms = RoomBubbleStore(rooms: records.map(\.room))
        runtime.$state.sink { [weak self] state in
            guard let self else { return }
            guard case .running = state else { self.ready = false; return }
            self.ready = true
            self.hasStarted = true
            if self.needsSave { self.save() }
        }.store(in: &subscriptions)
    }

    func addRoom() {
        guard ready else { return }
        records.append(SavedRoom(room: rooms.addRoom()))
        save()
    }

    private func save() {
        // On failure the rooms stay in memory; the next save or activation tries again.
        needsSave = !archive.save(records)
    }
}
#endif
