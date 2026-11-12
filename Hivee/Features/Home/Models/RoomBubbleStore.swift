#if os(iOS)
import SwiftUI
import Combine

final class RoomBubbleStore: ObservableObject {
    @Published private(set) var layout: HoneycombLayout
    /// Deleted rooms whose bubbles are shrinking in place before leaving the layout.
    @Published private(set) var vanishingRoomIDs: Set<UUID> = []
    private(set) var rooms: [Room]

    init(rooms: [Room] = []) {
        self.rooms = rooms
        layout = HoneycombLayout(rooms: rooms)
    }

    /// Data only: the room leaves the list immediately. Its bubble stays on Home, for example as
    /// the landing spot of a zoom back, until `vanishRoom` removes it.
    func removeRoom(_ id: UUID) {
        rooms.removeAll { $0.id == id }
    }

    /// Visual only: the bubble first shrinks in place, then it leaves the layout and one neighbor
    /// chain slides inward to close the gap.
    func vanishRoom(_ id: UUID) {
        guard layout.placements.contains(where: { $0.room?.id == id }), !vanishingRoomIDs.contains(id) else { return }
        vanishingRoomIDs.insert(id)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(BubbleAppearance.vanishSeconds))
            guard let self else { return }
            vanishingRoomIDs.remove(id)
            layout = layout.removing(id)
        }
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
