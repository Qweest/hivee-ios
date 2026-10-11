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
struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            AppRootView().previewDisplayName("Empty")
            AppRootView(initialRooms: Room.fixtures(count: 7)).previewDisplayName("Seven rooms")
            AppRootView(initialRooms: Room.fixtures(count: 40))
                .preferredColorScheme(.dark).previewDisplayName("Dark / 40 rooms")
            AppRootView(initialRooms: Room.fixtures(count: 500))
                .environment(\.dynamicTypeSize, .accessibility3).previewDisplayName("500 rooms / large type")
        }
    }
}

#endif

#endif
