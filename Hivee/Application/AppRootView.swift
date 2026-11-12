#if os(iOS)
import SwiftUI

struct AppRootView: View {
    @ObservedObject var rooms: RoomService

    var body: some View {
        RoomNavigation(rooms: rooms.rooms, addRoom: rooms.addRoom,
                       inviteURL: rooms.inviteURL(for:), createInvite: rooms.createInvite(for:),
                       deleteRoom: rooms.deleteRoom)
            .overlay {
                if !rooms.hasStarted { StartupCoverView() }
            }
            .alert("Couldn’t Delete Room", isPresented: Binding(
                get: { rooms.deletionFailure != nil }, set: { if !$0 { rooms.deletionFailure = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("“\(rooms.deletionFailure?.name ?? "The room")” is back on Home. Try deleting it again.")
            }
    }
}
#endif
