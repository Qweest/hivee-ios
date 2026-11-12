#if os(iOS)
import SwiftUI

/// Home and the rooms it opens, shared by the running app and the demo previews.
struct RoomNavigation: View {
    @ObservedObject var rooms: RoomBubbleStore
    let addRoom: () -> Void
    /// Removes the room's data and saves; called the moment deletion is confirmed.
    let deleteRoom: (UUID) -> Void
    /// The path holds copies of the open rooms, so a room screen keeps its content after the
    /// room's data is deleted, through the zoom back to Home.
    @State private var path: [Room] = []
    @State private var transitionRoomID: UUID?
    /// A deleted room whose bubble waits for the zoom back before shrinking away.
    @State private var pendingVanish: UUID?
    @Namespace private var roomTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(rooms: rooms, transitionNamespace: roomTransition, transitionRoomID: transitionRoomID,
                     addRoom: addRoom, openRoom: open)
                .navigationDestination(for: Room.self) { room in
                    destination(for: room)
                }
        }
    }

    @ViewBuilder
    private func destination(for room: Room) -> some View {
        let chat = ChatRoomView(room: room) { delete(room.id) }
            .onDisappear { vanish(room.id) }
        if reduceMotion {
            chat
        } else {
            chat.navigationTransition(.zoom(sourceID: room.id, in: roomTransition))
        }
    }

    private func open(_ room: Room) {
        // An interrupted back gesture can leave a stale entry; settle the stack before pushing.
        guard path.isEmpty else {
            path.removeAll()
            DispatchQueue.main.async {
                guard path.isEmpty else { return }
                transitionRoomID = room.id
                path = [room]
            }
            return
        }
        transitionRoomID = room.id
        path = [room]
    }

    /// Optimistic: the data is deleted and saved immediately. The bubble stays as the zoom's
    /// landing spot and shrinks away once the room screen has gone.
    private func delete(_ id: UUID) {
        deleteRoom(id)
        pendingVanish = id
        path.removeAll()
        // Fallback in case the room screen never reports disappearing.
        Task {
            try? await Task.sleep(for: .seconds(1))
            vanish(id)
        }
    }

    private func vanish(_ id: UUID) {
        guard pendingVanish == id else { return }
        pendingVanish = nil
        if transitionRoomID == id { transitionRoomID = nil }
        rooms.vanishRoom(id)
    }
}
#endif
