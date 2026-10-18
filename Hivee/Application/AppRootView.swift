#if os(iOS)
import SwiftUI

struct AppRootView: View {
    @ObservedObject var messaging: MessagingService
    @State private var path: [UUID] = []
    @State private var transitionRoomID: UUID?
    @Namespace private var roomTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(rooms: messaging.rooms, transitionNamespace: roomTransition,
                     transitionRoomID: transitionRoomID, addRoom: messaging.addRoom) { room in
                if !path.isEmpty {
                    path.removeAll()
                    DispatchQueue.main.async {
                        guard path.isEmpty else { return }
                        transitionRoomID = room.id
                        path = [room.id]
                    }
                    return
                }
                transitionRoomID = room.id
                path = [room.id]
            }
            .allowsHitTesting(messaging.ready)
            .navigationDestination(for: UUID.self) { id in
                if let room = messaging.rooms.rooms.first(where: { $0.id == id }) {
                    let chat = ChatView(room: room, conversation: messaging.conversation(id),
                        connectionState: messaging.states[id] ?? .creating,
                        loadHistory: {
                            await messaging.loadHistory(id)
                            return messaging.firstUnreadMessageID(id)
                        },
                        visibleMessages: { messaging.setVisibleMessages($0, roomID: id) },
                        deleteRoom: {
                            if path.last == id { path.removeAll() }
                            messaging.deleteRoom(id)
                        })
                    Group {
                        if !reduceMotion { chat.navigationTransition(.zoom(sourceID: id, in: roomTransition)) }
                        else { chat }
                    }
                    .task { await messaging.openRoom(id) }
                    .onDisappear { messaging.closeChat(id) }
                }
            }
        }
        .overlay {
            if !messaging.hasStarted { StartupCoverView() }
        }
        .onOpenURL(perform: messaging.openURL)
        .onChange(of: messaging.destination) { _, id in
            guard let id else { return }
            transitionRoomID = nil
            path = [id]
            messaging.destination = nil
        }
        .alert("Couldn’t join chat", isPresented: Binding(get: { messaging.error != nil }, set: { if !$0 { messaging.error = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(messaging.error ?? "") }
    }

}
#endif
