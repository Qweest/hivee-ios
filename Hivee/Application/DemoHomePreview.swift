#if os(iOS) && DEBUG
import SwiftUI

/// Session-only rooms for previews, with the real Home and room navigation. No engine or persistence.
struct DemoHomePreview: View {
    @StateObject private var rooms: RoomBubbleStore

    init(initialRooms: [Room] = []) {
        _rooms = StateObject(wrappedValue: RoomBubbleStore(rooms: initialRooms))
    }

    var body: some View {
        RoomNavigation(rooms: rooms, addRoom: { rooms.addRoom() }, deleteRoom: rooms.removeRoom)
    }
}

#endif
