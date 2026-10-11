#if os(iOS) && DEBUG
import SwiftUI

/// Owns session-only rooms and conversations. No engine or persistence in this milestone.
struct DemoHomePreview: View {
    @StateObject private var rooms: RoomBubbleStore
    @State private var path: [UUID] = []
    @State private var transitionRoomID: UUID?
    @State private var conversations: [UUID: Conversation] = [:]
    @Namespace private var roomTransition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(initialRooms: [Room] = []) {
        _rooms = StateObject(wrappedValue: RoomBubbleStore(rooms: initialRooms))
    }

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(rooms: rooms, transitionNamespace: roomTransition,
                     transitionRoomID: transitionRoomID, addRoom: {
                let isFirst = rooms.rooms.isEmpty
                let room = rooms.addRoom()
                conversations[room.id] = DemoConversationFactory.make(populated: isFirst)
            }) { room in
                guard path.isEmpty else { return }
                if conversations[room.id] == nil {
                    conversations[room.id] = DemoConversationFactory.make(populated: false)
                }
                transitionRoomID = room.id
                path.append(room.id)
            }
            .navigationDestination(for: UUID.self) { id in
                if let room = rooms.rooms.first(where: { $0.id == id }), let conversation = conversations[id] {
                    if !reduceMotion {
                        ChatView(room: room, conversation: conversation)
                            .navigationTransition(.zoom(sourceID: id, in: roomTransition))
                    } else {
                        ChatView(room: room, conversation: conversation)
                    }
                }
            }
        }
    }
}

#endif
