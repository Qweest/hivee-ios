#if os(iOS)
import SwiftUI

struct AppRootView: View {
    @ObservedObject var rooms: RoomService

    var body: some View {
        RoomNavigation(rooms: rooms.rooms, addRoom: rooms.addRoom, deleteRoom: rooms.deleteRoom)
            .overlay {
                if !rooms.hasStarted { StartupCoverView() }
            }
    }
}
#endif
