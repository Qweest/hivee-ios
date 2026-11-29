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

#endif
