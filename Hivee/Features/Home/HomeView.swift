#if os(iOS)
import SwiftUI

struct HomeView: View {
    @ObservedObject var rooms: RoomBubbleStore
    let transitionNamespace: Namespace.ID
    let transitionRoomID: UUID?
    var addRoom: (() -> Void)? = nil
    let openRoom: (Room) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            BubbleScrollView(layout: rooms.layout,
                             unreadCounts: rooms.unreadCounts,
                             safeAreaInsets: geometry.safeAreaInsets,
                             transitionNamespace: transitionNamespace, transitionRoomID: transitionRoomID,
                             openRoom: openRoom,
                             reduceMotion: reduceMotion, addRoom: {
                                 if let addRoom { addRoom() } else { rooms.addRoom() }
                             })
            .ignoresSafeArea(.container)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)

    }
}

#if DEBUG
#Preview("Empty") {
    DemoHomePreview()
}

#Preview("Seven rooms") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 7))
}

#Preview("Dark / 40 rooms") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 40))
        .preferredColorScheme(.dark)
}

#Preview("500 rooms / large type") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 500))
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif
#endif
