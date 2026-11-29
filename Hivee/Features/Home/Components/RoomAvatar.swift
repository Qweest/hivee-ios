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
/// Sizes from Home's largest bubble down to a small badge.
struct RoomAvatarGallery: View {
    var body: some View {
        let rooms = Room.fixtures(count: 4)
        VStack(spacing: 24) {
            HStack {
                RoomAvatar(room: rooms[0], diameter: 140)
                RoomAvatar(room: rooms[1], diameter: 80)
                RoomAvatar(room: rooms[2], diameter: 30)
            }
            HStack {
                ForEach(rooms) { RoomAvatar(room: $0, diameter: 60) }
            }
        }
    }
}

#Preview("Sizes") { RoomAvatarGallery() }
#Preview("Dark, large text", traits: .darkLargeText()) { RoomAvatarGallery() }
#endif

#endif
