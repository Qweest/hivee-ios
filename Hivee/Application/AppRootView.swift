#if os(iOS)
import SwiftUI

struct AppRootView: View {
    @ObservedObject var rooms: RoomService
    let conversations: ConversationService

    var body: some View {
        RoomNavigation(rooms: rooms.rooms, chatRooms: rooms.chatRooms, addRoom: rooms.addRoom,
                       prepareInvite: rooms.prepareInvite(for:), deleteRoom: rooms.deleteRoom,
                       messageActions: conversations.actions(for:), updateRoom: rooms.updateRoom,
                       isHomeRevealed: rooms.hasStarted)
            .overlay {
                if !rooms.hasStarted { StartupCoverView() }
            }
            .onOpenURL(perform: rooms.openInviteLink)
    }
}
#endif
