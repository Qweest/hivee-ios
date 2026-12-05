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
    /// Joins the room of a Hivee invite link tapped in a message.
    var openInvite: (URL) -> Void = { _ in }
    /// Whether Home can be seen yet; the running app keeps it under the startup cover at first.
    var isHomeRevealed = true
    /// Previews only: Home opens in editing.
    var startsEditing = false
    /// Previews only: a Close button on Home, for the preview catalog's full-screen Home.
    var previewClose: (() -> Void)? = nil
    /// Debug builds only: a button on Home that opens the preview catalog.
    var openPreviewCatalog: (() -> Void)? = nil
    /// The path holds copies of the open rooms, so a room screen keeps its content after the
    /// room's data is deleted, through the zoom back to Home.
    @State private var path: [Room] = []
    @State private var transitionRoomID: UUID?
    /// A deleted room whose bubble waits for the zoom back before shrinking away.
    @State private var pendingVanish: UUID?
    /// A problem for an open room; the alert appears once its screen has gone.
    @State private var pendingProblem: RoomProblem?
    @State private var shownProblem: RoomProblem?
    /// The room an invite link asked to open, waiting for Home to be seen and to settle on it.
    @State private var pendingOpenID: UUID?
    /// The room Home glides to before it opens.
    @State private var focusRoomID: UUID?
    /// Home moves to `focusRoomID` in one step instead of gliding.
    @State private var focusJumps = false
    /// A tapped notification's room, waiting for Home to be seen.
    @State private var showingID: UUID?
    /// The room that zooms open and closed on this visit, decided as it opens, so changing Reduce
    /// Motion during a visit doesn't rebuild the room screen.
    @State private var zoomingRoomID: UUID?
    /// When Home's launch intro is over: a room waiting to open from a link opens after it.
    @State private var introEnd: ContinuousClock.Instant?
    /// A room deleted from Home, waiting for its confirmation.
    @State private var confirmingDeletion: Room?
    @Namespace private var roomTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Reduce Motion as it is now, for `push`. Bubbles and Home keep the open action they were
    /// first built with (their equality leaves actions out), and an environment value read through
    /// such an older copy of this view can be out of date; state is always current.
    @State private var reducesMotion = false

    /// Lets a new room's bubble emerge from Add, and Home settle on it, before it zooms open.
    private static let openDelay: Duration = .milliseconds(700)
    /// How long a notification's room waits after Home jumps to it, for the bubble to be laid out.
    private static let jumpSettle: Duration = .milliseconds(50)
    /// How long a deleted room's bubble waits for its screen to report disappearing before it
    /// shrinks away anyway.
    private static let vanishFallbackDelay: Duration = .seconds(1)

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(rooms: rooms, unreadCounts: chatRooms.unreadCounts, transitionNamespace: roomTransition,
                     transitionRoomID: transitionRoomID, focusRoomID: focusRoomID, focusJumps: focusJumps, addRoom: addRoom, openRoom: open,
                     deleteRoom: deleteFromHome, isRevealed: isHomeRevealed, isEditing: startsEditing)
                .equatable()
                .toolbar {
                    if let previewClose {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Close", systemImage: "xmark", action: previewClose)
                        }
                    }
                    if let openPreviewCatalog {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Previews", systemImage: "square.grid.2x2", action: openPreviewCatalog)
                        }
                    }
                }
                .navigationDestination(for: Room.self) { room in
                    destination(for: room)
                }
        }
        // The room on top counts as open from when it is pushed until it starts leaving. Opening
        // also sets it together with the push, so its messages count as read from the first frame.
        .onChange(of: path.last?.id, initial: true) { _, id in chatRooms.openRoomID = id }
        .onChange(of: reduceMotion, initial: true) { _, reduces in reducesMotion = reduces }
        .onChange(of: chatRooms.roomToOpen, initial: true) { _, id in
            guard let id else { return }
            chatRooms.roomToOpen = nil
            // Already open: stay. Popping and re-pushing the same room leaves a blank screen.
            guard path.last?.id != id else { return }
            pendingOpenID = id
        }
        // A tapped notification: no intro to wait for and no glide. Once Home can be seen, it jumps
        // to the room's bubble and the room zooms open from it straight away.
        .onChange(of: chatRooms.roomToShow, initial: true) { _, id in
            guard let id else { return }
            chatRooms.roomToShow = nil
            if pendingOpenID == id { pendingOpenID = nil }
            guard path.last?.id != id else { return }
            showingID = id
        }
        .task(id: OpenRequest(roomID: showingID, isHomeRevealed: isHomeRevealed)) {
            guard isHomeRevealed, let id = showingID else { return }
            guard let room = rooms.rooms.first(where: { $0.id == id }) else {
                showingID = nil
                return
            }
            focusJumps = true
            focusRoomID = id
            // One layout pass puts the bubble in place, so the zoom starts from where it is. The
            // request is cleared only afterwards: clearing it changes this task's id and cancels it.
            try? await Task.sleep(for: Self.jumpSettle)
            focusRoomID = nil
            focusJumps = false
            showingID = nil
            guard path.last?.id != id else { return }
            push(room)
        }
        .onChange(of: isHomeRevealed, initial: true) { _, revealed in
            if revealed, introEnd == nil { introEnd = .now + HomeIntro.length }
        }
        // A link's room opens only once Home can be seen and its launch intro has played, so the
        // user sees Home settle on the room before it zooms open, even when the link launched the app.
        .task(id: OpenRequest(roomID: pendingOpenID, isHomeRevealed: isHomeRevealed)) {
            guard isHomeRevealed, let id = pendingOpenID, let introEnd else { return }
            let introLeft = max(.zero, introEnd - .now)
            if introLeft > .zero { try? await Task.sleep(for: introLeft) }
            guard !Task.isCancelled else { return }
            // Home glides to the room (a new one is already centered), then it opens.
            focusRoomID = id
            try? await Task.sleep(for: Self.openDelay)
            guard !Task.isCancelled else { return }
            pendingOpenID = nil
            focusRoomID = nil
            guard path.last?.id != id, let room = rooms.rooms.first(where: { $0.id == id }) else { return }
            // Pushing replaces any room that is open in one step, rather than pop then push.
            push(room)
        }
        .onChange(of: chatRooms.problem) { _, problem in
            guard let problem else { return }
            chatRooms.problem = nil
            handle(problem)
        }
        .roomDeletionAlert(for: $confirmingDeletion, delete: deleteNow)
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
                                isOutdated: chatRooms.isOutdated(room.id),
                                actions: messageActions(room.id),
                                prepareInvite: { await prepareInvite(room.id) },
                                deleteRoom: { delete(room.id) }, updateRoom: updateRoom, openInvite: openInvite)
            .onDisappear { screenGone(room) }
        if zoomingRoomID == room.id {
            chat.navigationTransition(.zoom(sourceID: room.id, in: roomTransition))
        } else {
            chat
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
        zoomingRoomID = reducesMotion ? nil : room.id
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
            try? await Task.sleep(for: Self.vanishFallbackDelay)
            vanish(id)
            if path.isEmpty { rooms.holdsMoves = false }
        }
    }

    /// From a bubble's delete button while editing Home: the same rule as the room menu. The room
    /// is deleted and saved at once and its bubble shrinks away where it is.
    private func deleteFromHome(_ room: Room) {
        if chatRooms.state(for: room.id).asksBeforeDeleting {
            confirmingDeletion = room
        } else {
            deleteNow(room)
        }
    }

    private func deleteNow(_ room: Room) {
        deleteRoom(room.id)
        rooms.vanishRoom(room.id)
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
        // Back on Home: rooms with new activity move now that the zoom has landed, and the closed
        // room's bubble no longer needs to stay rendered or centered on a resize.
        if path.isEmpty {
            rooms.holdsMoves = false
            if transitionRoomID == room.id { transitionRoomID = nil }
        }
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

    private struct OpenRequest: Equatable {
        let roomID: UUID?
        let isHomeRevealed: Bool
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
