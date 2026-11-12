#if os(iOS)
import SwiftUI

struct AppRootView: View {
    @ObservedObject var rooms: RoomService

    var body: some View {
        NavigationStack {
            // Room bubbles have no destination; only Add acts.
            HomeView(rooms: rooms.rooms, addRoom: rooms.addRoom)
                .allowsHitTesting(rooms.ready)
        }
        .overlay {
            if !rooms.hasStarted { StartupCoverView() }
        }
    }
}
#endif
