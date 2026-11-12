#if os(iOS)
import SwiftUI
import Combine

final class RoomBubbleStore: ObservableObject {
    @Published private(set) var layout: HoneycombLayout
    private(set) var rooms: [Room]

    init(rooms: [Room] = []) {
        self.rooms = rooms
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
