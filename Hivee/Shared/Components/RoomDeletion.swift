#if os(iOS)
import SwiftUI

extension RoomConnectionState {
    /// Deleting asks first only once the room has a conversation to lose: connected, or left by
    /// the other person. A room still making or showing its invite, or still connecting, goes at once.
    var asksBeforeDeleting: Bool { self == .ready || self == .left }
}

extension View {
    /// The confirmation before deleting a room, the same from the room menu and from Home.
    func roomDeletionAlert(for room: Binding<Room?>, delete: @escaping (Room) -> Void) -> some View {
        modifier(RoomDeletionAlert(room: room, delete: delete))
    }
}

private struct RoomDeletionAlert: ViewModifier {
    @Binding var room: Room?
    let delete: (Room) -> Void
    /// The name in the title, kept after the room is cleared so the alert doesn't redraw with an
    /// empty name while it animates away.
    @State private var shownName = ""

    func body(content: Content) -> some View {
        content
            .alert("Delete “\(shownName)”?", isPresented: Binding(get: { room != nil }, set: { if !$0 { room = nil } }),
                   presenting: room) { shown in
                Button("Delete", role: .destructive) { delete(shown) }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("This room will be removed from this device.")
            }
            .onChange(of: room?.name, initial: true) { _, name in
                if let name { shownName = name }
            }
    }
}

#if DEBUG
#Preview("Asking") {
    Color.clear.roomDeletionAlert(for: .constant(Room.fixtures(count: 1)[0])) { _ in }
}

#Preview("Asking / dark / large type") {
    Color.clear.roomDeletionAlert(for: .constant(Room.fixtures(count: 1)[0])) { _ in }
        .preferredColorScheme(.dark)
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif
#endif
