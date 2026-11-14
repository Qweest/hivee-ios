#if os(iOS)
import SwiftUI

struct HomeView: View {
    @ObservedObject var rooms: RoomBubbleStore
    /// Unread messages per room, shown as a badge on its bubble.
    var unreadCounts: [UUID: Int] = [:]
    let transitionNamespace: Namespace.ID
    /// The open room, kept rendered as the zoom transition's source.
    var transitionRoomID: UUID? = nil
    let addRoom: () -> Void
    let openRoom: (Room) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            BubbleScrollView(layout: rooms.layout, safeAreaInsets: geometry.safeAreaInsets,
                             transitionNamespace: transitionNamespace, transitionRoomID: transitionRoomID,
                             vanishingRoomIDs: rooms.vanishingRoomIDs, unreadCounts: unreadCounts,
                             reduceMotion: reduceMotion, addRoom: addRoom, openRoom: openRoom)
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

#Preview("Seven rooms / unread") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 7), unread: true)
}

#Preview("Seven rooms / invite fails") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 7), invitesFail: true)
}

#Preview("500 rooms / large type") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 500))
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif
#endif
