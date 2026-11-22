#if os(iOS)
import SwiftUI

/// Home and the rooms it opens, shared by the running app and the demo previews.
struct RoomNavigation: View {
    @ObservedObject var rooms: RoomBubbleStore
    @ObservedObject var chatRooms: ChatRoomStore
    let addRoom: () -> Void
    /// Asks for the room's invite link if it has none; failures arrive as problems.
    let prepareInvite: (UUID) async -> Void
    /// Removes the room's data and saves; called the moment deletion is confirmed.
    let deleteRoom: (UUID) -> Void
    /// Loading, sending and deleting a room's messages.
    let messageActions: (UUID) -> MessageActions
    /// A new name or color for a room, from its edit sheet.
    var updateRoom: (Room) -> Void = { _ in }
    /// Whether Home can be seen yet; the running app keeps it under the startup cover at first.
    var isHomeRevealed = true
    /// The path holds copies of the open rooms, so a room screen keeps its content after the
    /// room's data is deleted, through the zoom back to Home.
    @State private var path: [Room] = []
    @State private var transitionRoomID: UUID?
    /// A deleted room whose bubble waits for the zoom back before shrinking away.
    @State private var pendingVanish: UUID?
    /// A problem for an open room; the alert appears once its screen has gone.
    @State private var pendingProblem: RoomProblem?
    @State private var shownProblem: RoomProblem?
    @Namespace private var roomTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Lets a new room's bubble emerge from Add, and Home settle on it, before it zooms open.
    private static let openDelay: Duration = .milliseconds(700)

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(rooms: rooms, unreadCounts: chatRooms.unreadCounts, transitionNamespace: roomTransition,
                     transitionRoomID: transitionRoomID, addRoom: addRoom, openRoom: open,
                     isRevealed: isHomeRevealed)
                .navigationDestination(for: Room.self) { room in
                    destination(for: room)
                }
        }
        // The room on top counts as open from when it is pushed until it starts leaving. Opening
        // also sets it together with the push, so the room starts with its unread count.
        .onChange(of: path.last?.id, initial: true) { _, id in chatRooms.openRoomID = id }
        .onChange(of: chatRooms.roomToOpen) { _, id in
            guard let id else { return }
            chatRooms.roomToOpen = nil
            // Already open: stay. Popping and re-pushing the same room leaves a blank screen.
            guard path.last?.id != id else { return }
            Task {
                try? await Task.sleep(for: Self.openDelay)
                guard path.last?.id != id, let room = rooms.rooms.first(where: { $0.id == id }) else { return }
                if path.isEmpty {
                    open(room)
                } else {
                    // Another room is open: replace it in one step rather than pop then push.
                    push(room)
                }
            }
        }
        .onChange(of: chatRooms.problem) { _, problem in
            guard let problem else { return }
            chatRooms.problem = nil
            handle(problem)
        }
        .alert(alertTitle, isPresented: Binding(
            get: { shownProblem != nil }, set: { if !$0 { shownProblem = nil } }
        ), presenting: shownProblem) { _ in
            Button("OK", role: .cancel) {}
        } message: { problem in
            Text(alertMessage(problem))
        }
    }

    @ViewBuilder
    private func destination(for opened: Room) -> some View {
        // The room as it is now, so edits show at once; the path's copy once it is deleted.
        let room = rooms.rooms.first { $0.id == opened.id } ?? opened
        let chat = ChatRoomView(room: room, state: chatRooms.state(for: room.id),
                                messages: chatRooms.messages(for: room.id),
                                newMessageCount: chatRooms.newMessageCount(for: room.id),
                                unreadCount: chatRooms.unreadWhenOpened[room.id] ?? 0,
                                actions: messageActions(room.id),
                                prepareInvite: { await prepareInvite(room.id) },
                                deleteRoom: { delete(room.id) }, updateRoom: updateRoom)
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
                push(room)
            }
            return
        }
        push(room)
    }

    private func push(_ room: Room) {
        rooms.holdsMoves = true
        chatRooms.openRoomID = room.id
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
            if path.isEmpty { rooms.holdsMoves = false }
        }
    }

    /// An open room closes before its alert; a failed join's bubble then shrinks away.
    private func handle(_ problem: RoomProblem) {
        let isOpen = path.last?.id == problem.room.id
        switch problem.kind {
        case .invite:
            // Leaving the room before its link was ready is not worth an alert.
            guard isOpen else { return }
        case .join:
            if isOpen { pendingVanish = problem.room.id } else { rooms.vanishRoom(problem.room.id) }
        case .delete:
            break
        }
        if isOpen {
            pendingProblem = problem
            path.removeAll()
        } else {
            shownProblem = problem
        }
    }

    private func screenGone(_ room: Room) {
        vanish(room.id)
        // Back on Home: rooms with new activity move now that the zoom has landed.
        if path.isEmpty { rooms.holdsMoves = false }
        if pendingProblem?.room.id == room.id {
            shownProblem = pendingProblem
            pendingProblem = nil
        }
    }

    private func vanish(_ id: UUID) {
        guard pendingVanish == id else { return }
        pendingVanish = nil
        if transitionRoomID == id { transitionRoomID = nil }
        rooms.vanishRoom(id)
    }

    private var alertTitle: String {
        switch shownProblem?.kind {
        case .invite: "Couldn’t Create Invite Link"
        case .join: "Couldn’t Join Room"
        case .delete: "Couldn’t Delete Room"
        case nil: ""
        }
    }

    private func alertMessage(_ problem: RoomProblem) -> String {
        switch problem.kind {
        case .invite: "Check your internet connection, then open “\(problem.room.name)” again to try again."
        case .join: "The invitation may already have been used or deleted. Check your internet connection and ask for a new link."
        case .delete: "“\(problem.room.name)” is back on Home. Try deleting it again."
        }
    }
}
#endif
