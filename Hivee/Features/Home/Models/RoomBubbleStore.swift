#if os(iOS)
import SwiftUI
import Combine

final class RoomBubbleStore: ObservableObject {
    @Published private(set) var layout: HoneycombLayout {
        didSet { if layout.revision != oldValue.revision { onLayoutChange?() } }
    }
    /// Called after rooms move to new cells (added, removed, restored or moved next to Add), and when a
    /// move is held, so their places can be saved.
    var onLayoutChange: (() -> Void)?
    /// Deleted rooms whose bubbles are shrinking in place before leaving the layout.
    @Published private(set) var vanishingRoomIDs: Set<UUID> = []
    private(set) var rooms: [Room]
    /// While a room is open, rooms with new activity wait to move next to Add until Home is seen
    /// again, so the open room's bubble is still where the zoom back lands, and moves after.
    var holdsMoves = false {
        didSet { if !holdsMoves { applyPendingMoves() } }
    }
    /// While Home is being edited, rooms with new activity also wait, so a delete button never
    /// slides out from under the finger; they move once editing ends.
    var holdsMovesWhileEditing = false {
        didSet { if !holdsMovesWhileEditing { applyPendingMoves() } }
    }
    private var movesHeld: Bool { holdsMoves || holdsMovesWhileEditing }
    /// Rooms waiting to move next to Add, oldest activity first.
    private var pendingCenterIDs: [UUID] = []
    /// Moves asked for in one turn of the main thread (one engine event can bring several rooms)
    /// are applied together, so every room that moves is drawn travelling.
    private var movesScheduled = false

    init(rooms: [Room] = [], savedCells: [UUID: HoneycombCell] = [:]) {
        self.rooms = rooms
        layout = HoneycombLayout(rooms: rooms, savedCells: savedCells)
    }

    /// Data only: the room leaves the list immediately. Its bubble stays on Home, for example as
    /// the landing spot of a zoom back, until `vanishRoom` removes it.
    func removeRoom(_ id: UUID) {
        rooms.removeAll { $0.id == id }
    }

    /// Visual only: the bubble first shrinks in place, then it leaves the layout and one neighbor
    /// chain slides inward to close the gap.
    func vanishRoom(_ id: UUID) {
        // A room restored after a failed deletion keeps its bubble.
        guard !rooms.contains(where: { $0.id == id }),
              layout.placements.contains(where: { $0.room?.id == id }), !vanishingRoomIDs.contains(id) else { return }
        vanishingRoomIDs.insert(id)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(BubbleAppearance.vanishSeconds))
            // Skip if the room was restored while its bubble was shrinking.
            guard let self, vanishingRoomIDs.remove(id) != nil else { return }
            layout = layout.removing(id)
            applyPendingMoves()
        }
    }

    /// Reverts a deletion: the room returns to the data, and its bubble grows back if it was
    /// still on Home or re-enters the layout as a new arrival.
    func restoreRoom(_ room: Room) {
        guard !rooms.contains(where: { $0.id == room.id }) else { return }
        rooms.append(room)
        rooms.sort { $0.createdAt < $1.createdAt }
        if vanishingRoomIDs.remove(room.id) == nil, !layout.placements.contains(where: { $0.room?.id == room.id }) {
            layout = layout.inserting(room)
        }
    }

    /// Changes a room's details, such as its name or color, keeping its place on Home.
    func updateRoom(_ room: Room) {
        guard let index = rooms.firstIndex(where: { $0.id == room.id }), rooms[index] != room else { return }
        rooms[index] = room
        layout = layout.replacing(room)
    }

    /// New activity in a room (a message sent or received) moves its bubble next to Add, unless
    /// it is already there. The move waits while a room is open or a deleted bubble is shrinking.
    func bringToCenter(_ id: UUID) {
        guard rooms.contains(where: { $0.id == id }) else { return }
        let queueChanged = pendingCenterIDs.last != id
        pendingCenterIDs.removeAll { $0 == id }
        pendingCenterIDs.append(id)
        if movesHeld || !vanishingRoomIDs.isEmpty {
            // Saved as if already moved, so the move isn't lost if the app ends before Home is seen.
            if queueChanged { onLayoutChange?() }
        } else if !movesScheduled {
            movesScheduled = true
            DispatchQueue.main.async { [weak self] in
                self?.movesScheduled = false
                self?.applyPendingMoves()
            }
        }
    }

    private func applyPendingMoves() {
        guard !movesHeld, vanishingRoomIDs.isEmpty, !pendingCenterIDs.isEmpty else { return }
        let next = layout.movingToCenter(pendingCenterIDs.filter { id in rooms.contains { $0.id == id } })
        pendingCenterIDs.removeAll()
        if next.revision != layout.revision { layout = next }
    }

    /// Each room's cell as it will be once the shrinking bubbles have left and the held moves have
    /// played: what is saved, so a relaunch puts rooms where the user would have seen them next.
    var cellsForSaving: [UUID: HoneycombCell] {
        var next = layout
        for id in vanishingRoomIDs { next = next.removing(id) }
        return next.movingToCenter(pendingCenterIDs.filter { id in rooms.contains { $0.id == id } }).roomCells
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
