#if os(iOS)
import SwiftUI

/// The room's color, scattered with its emoji at random sizes, softly blurred. Compared by what it
/// draws, so renaming the room, letter by letter, does not redraw the blurred emoji.
struct RoomBackground: View, Equatable {
    let room: Room
    @Environment(\.colorScheme) private var colorScheme

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.room.id == rhs.room.id && lhs.room.emoji == rhs.room.emoji && lhs.room.paletteIndex == rhs.room.paletteIndex
    }

    private enum Appearance {
        static let emojiOpacity = 0.45
        static let blurRadius: CGFloat = 3
    }

    var body: some View {
        let seed = EmojiScatter.seed(for: room.id)
        BubbleAppearance.gradient(index: room.paletteIndex, dark: colorScheme == .dark)
            .overlay {
                // One drawing surface rather than a view per emoji.
                Canvas { context, size in
                    context.opacity = Appearance.emojiOpacity
                    for stamp in EmojiScatter.stamps(in: size, seed: seed) {
                        var stampContext = context
                        stampContext.translateBy(x: stamp.center.x, y: stamp.center.y)
                        stampContext.rotate(by: .degrees(stamp.rotationDegrees))
                        stampContext.draw(Text(room.emoji).font(.system(size: stamp.size)), at: .zero)
                    }
                }
                .blur(radius: Appearance.blurRadius)
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Light") {
    RoomBackground(room: Room.fixtures(count: 1)[0])
}

#Preview("Dark") {
    RoomBackground(room: Room.fixtures(count: 4)[3])
        .preferredColorScheme(.dark)
}

#Preview("Landscape") {
    RoomBackground(room: Room.fixtures(count: 6)[5])
        .frame(width: 874, height: 402)
}
#endif

#endif
