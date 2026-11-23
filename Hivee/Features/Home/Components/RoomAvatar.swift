#if os(iOS)
import SwiftUI

/// A room's identity on Home, independent of button behavior and navigation: the room's emoji on
/// its color.
struct RoomAvatar: View {
    @Environment(\.colorScheme) private var colorScheme
    let room: Room
    let diameter: CGFloat

    var body: some View {
        Circle()
            .fill(BubbleAppearance.gradient(index: room.paletteIndex, dark: colorScheme == .dark))
            .overlay {
                Text(room.emoji)
                    .font(.system(size: diameter * BubbleMetrics.roomEmojiSize / BubbleMetrics.diameter))
            }
            .frame(width: diameter, height: diameter)
            .contentShape(Circle())
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Sizes") {
    let rooms = Room.fixtures(count: 3)
    HStack {
        RoomAvatar(room: rooms[0], diameter: 140)
        RoomAvatar(room: rooms[1], diameter: 80)
        RoomAvatar(room: rooms[2], diameter: 30)
    }
}

#Preview("Dark") {
    HStack {
        ForEach(Room.fixtures(count: 4)) { RoomAvatar(room: $0, diameter: 80) }
    }
    .preferredColorScheme(.dark)
}
#endif

#endif
