#if os(iOS) && DEBUG
import SwiftUI

/// Session-only rooms for previews. No engine or persistence.
struct DemoHomePreview: View {
    @StateObject private var rooms: RoomBubbleStore

    init(initialRooms: [Room] = []) {
        _rooms = StateObject(wrappedValue: RoomBubbleStore(rooms: initialRooms))
    }

    var body: some View {
        NavigationStack {
            HomeView(rooms: rooms)
        }
    }
}

#endif
