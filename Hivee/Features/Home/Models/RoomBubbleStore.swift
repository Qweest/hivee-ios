#if os(iOS)
import SwiftUI
import Combine

final class RoomBubbleStore: ObservableObject {
    @Published private(set) var layout: HoneycombLayout
    @Published private(set) var unreadCounts: [UUID: Int] = [:]
    private(set) var rooms: [Room]

    init(rooms: [Room] = []) {
        self.rooms = rooms
        layout = HoneycombLayout(rooms: rooms)
    }

    func setUnreadCount(_ count: Int, for id: UUID) {
        let count = max(0, count)
        guard unreadCounts[id, default: 0] != count else { return }
        unreadCounts[id] = count == 0 ? nil : count
    }

    func remove(_ id: UUID) {
        rooms.removeAll { $0.id == id }
        layout = HoneycombLayout(rooms: rooms)
    }

    func insert(_ room: Room) {
        guard !rooms.contains(where: { $0.id == room.id }) else { return }
        rooms.append(room)
        layout = layout.inserting(room)
    }

    func restore(_ room: Room, at index: Int) {
        guard !rooms.contains(where: { $0.id == room.id }) else { return }
        rooms.insert(room, at: min(index, rooms.count))
        layout = HoneycombLayout(rooms: rooms)
    }

    @discardableResult
    func addRoom() -> Room {
        // Monotonic dates keep rapid taps ordered even if wall time moves backwards.
        let date = max(Date(), (rooms.last?.createdAt ?? .distantPast).addingTimeInterval(0.001))
        let room = Room.random(createdAt: date, excludingNames: Set(rooms.map(\.name)))
        rooms.append(room)
        layout = layout.inserting(room)
        return room
    }
}

#endif
