#if os(iOS)
import SwiftUI

struct AppRootView: View {
    @ObservedObject var rooms: RoomService

    var body: some View {
        RoomNavigation(rooms: rooms.rooms, chatRooms: rooms.chatRooms, addRoom: rooms.addRoom,
                       prepareInvite: rooms.prepareInvite(for:), deleteRoom: rooms.deleteRoom)
            .overlay {
                if !rooms.hasStarted { StartupCoverView() }
            }
            .onOpenURL(perform: rooms.openInviteLink)
    }
}
#endif
