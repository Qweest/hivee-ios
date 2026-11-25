#if os(iOS)
import SwiftUI

/// The delete button on a room bubble's rim while Home is being edited: a gray rim badge with a
/// minus, 30° above the leading side, mirroring the unread badge. Only the badge itself takes the
/// tap: a wider tap area reached into the gaps between bubbles, where a tap meant to end editing
/// deleted a room.
struct RoomDeleteButton: View {
    let roomName: String
    /// Shown while editing; hidden, it shrinks away and takes no touches.
    var isShown = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RimBadge(fill: Color(uiColor: .systemGray), isShown: isShown) {
                Image(systemName: "minus").fontWeight(.bold).imageScale(.small)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(isShown)
        .accessibilityHidden(!isShown)
        .accessibilityLabel("Delete “\(roomName)”")
        .accessibilityIdentifier("delete-room")
    }
}

#if DEBUG
private struct RoomDeleteButtonPreview: View {
    var body: some View {
        let room = Room.fixtures(count: 1)[0]
        RoomBubble(room: room, unreadCount: 3) {}
            .overlay {
                RoomDeleteButton(roomName: room.name) {}
                    .offset(BubbleMetrics.deleteOffset)
            }
            .padding(40)
    }
}

#Preview("On a bubble") { RoomDeleteButtonPreview() }
#Preview("Dark") { RoomDeleteButtonPreview().preferredColorScheme(.dark) }
#Preview("Large type") { RoomDeleteButtonPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif
#endif
