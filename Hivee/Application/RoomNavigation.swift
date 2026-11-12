#if os(iOS)
import SwiftUI

/// Home and the rooms it opens, shared by the running app and the demo previews.
struct RoomNavigation: View {
    @ObservedObject var rooms: RoomBubbleStore
    let addRoom: () -> Void
    /// The room's saved invite link, shown immediately when the room opens.
    let inviteURL: (UUID) -> URL?
    /// Creates the room's invite link; throws when it cannot be made.
    let createInvite: (UUID) async throws -> URL
    /// Removes the room's data and saves; called the moment deletion is confirmed.
    let deleteRoom: (UUID) -> Void
    /// The path holds copies of the open rooms, so a room screen keeps its content after the
    /// room's data is deleted, through the zoom back to Home.
    @State private var path: [Room] = []
    @State private var transitionRoomID: UUID?
    /// A deleted room whose bubble waits for the zoom back before shrinking away.
    @State private var pendingVanish: UUID?
    /// A room whose link failed; the alert appears once its screen has gone.
    @State private var pendingInviteFailure: Room?
    @State private var inviteFailure: Room?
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
        .alert("Couldn’t Create Invite Link", isPresented: Binding(
            get: { inviteFailure != nil }, set: { if !$0 { inviteFailure = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Check your internet connection, then open “\(inviteFailure?.name ?? "the room")” again to try again.")
        }
    }

    @ViewBuilder
    private func destination(for room: Room) -> some View {
        let chat = ChatRoomView(room: room, inviteURL: inviteURL(room.id),
                                loadInvite: { try await createInvite(room.id) },
                                inviteFailed: { failInvite(room) },
                                deleteRoom: { delete(room.id) })
            .onDisappear { screenGone(room) }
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

    /// The link could not be made: return to Home, then explain once the room has closed.
    private func failInvite(_ room: Room) {
        guard path.last?.id == room.id else { return }
        pendingInviteFailure = room
        path.removeAll()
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

    private func screenGone(_ room: Room) {
        vanish(room.id)
        if pendingInviteFailure?.id == room.id {
            pendingInviteFailure = nil
            inviteFailure = room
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
