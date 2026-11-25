#if os(iOS)
import SwiftUI

extension RoomConnectionState {
    /// Deleting asks first only once the room has a conversation to lose: connected, or left by
    /// the other person. A room still making or showing its invite, or still connecting, goes at once.
    var asksBeforeDeleting: Bool { self == .ready || self == .left }
}

/// How the deletion question appears: an alert in the middle of the screen, or a dialog coming out
/// of the view it is attached to (on iPhone, a popover without Cancel: tapping outside cancels).
enum RoomDeletionStyle {
    case alert, dialog
}

extension View {
    /// The confirmation before deleting a room, worded the same from the room menu and from Home.
    /// Home asks with an alert, since its dialog would float unattached in the middle of the
    /// screen; the room menu asks with a dialog from its button.
    func roomDeletionAlert(for room: Binding<Room?>, style: RoomDeletionStyle = .alert,
                           delete: @escaping (Room) -> Void) -> some View {
        modifier(RoomDeletionAlert(room: room, style: style, delete: delete))
    }
}

private struct RoomDeletionAlert: ViewModifier {
    @Binding var room: Room?
    let style: RoomDeletionStyle
    let delete: (Room) -> Void
    /// The name in the title, kept after the room is cleared so the alert doesn't redraw with an
    /// empty name while it animates away.
    @State private var shownName = ""

    func body(content: Content) -> some View {
        Group {
            switch style {
            case .alert:
                content.alert(title, isPresented: isPresented, presenting: room, actions: actions, message: message)
            case .dialog:
                content.confirmationDialog(title, isPresented: isPresented, titleVisibility: .visible, presenting: room,
                                           actions: actions, message: message)
            }
        }
        .onChange(of: room?.name, initial: true) { _, name in
            if let name { shownName = name }
        }
    }

    private var title: String { "Delete “\(shownName)”?" }

    private var isPresented: Binding<Bool> {
        Binding(get: { room != nil }, set: { if !$0 { room = nil } })
    }

    @ViewBuilder private func actions(_ shown: Room) -> some View {
        Button("Delete", role: .destructive) { delete(shown) }
        Button("Cancel", role: .cancel) {}
    }

    private func message(_: Room) -> some View {
        Text("This room will be removed from this device.")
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

#Preview("Asking from a button") {
    Button("Room Options", systemImage: "ellipsis") {}
        .roomDeletionAlert(for: .constant(Room.fixtures(count: 1)[0]), style: .dialog) { _ in }
}
#endif
#endif
