#if os(iOS)
import SwiftUI

/// The room's color, scattered with its emoji at random sizes, with depth: the small emojis read
/// as far away (most blurred and faintest), the large ones as near (sharpest and strongest), and
/// near ones are drawn over far ones. Once the room is connected, the whole emoji picture goes a
/// little further out of focus, easing in when it connects, so the conversation stands in front.
/// Compared by what it draws, so renaming the room, letter by letter, does not redraw the blurred
/// emoji.
struct RoomBackground: View, Equatable {
    let room: Room
    /// The room has a conversation in front of the background.
    var isConnected = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The extra blur over every depth once the room is connected.
    private static let connectedBlur: CGFloat = 2

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.room.id == rhs.room.id && lhs.room.emoji == rhs.room.emoji && lhs.room.paletteIndex == rhs.room.paletteIndex
            && lhs.isConnected == rhs.isConnected
    }

    /// How each of the scatter's emoji sizes is drawn, far (smallest) to near (largest).
    private struct Depth {
        let size: CGFloat
        let blur: CGFloat
        let opacity: Double
    }

    /// Blur and opacity from the farthest size to the nearest, one per size the scatter makes.
    private static let depthLooks: [(blur: CGFloat, opacity: Double)] = [(5, 0.35), (3, 0.45), (1, 0.55)]

    private static let depths: [Depth] = zip(EmojiScatter.sizeTiers.map(\.size).sorted(), depthLooks).map {
        Depth(size: $0, blur: $1.blur, opacity: $1.opacity)
    }

    /// The depth whose size is closest.
    private static func depthIndex(for size: CGFloat) -> Int {
        depths.indices.min { abs(depths[$0].size - size) < abs(depths[$1].size - size) } ?? 0
    }

    var body: some View {
        let seed = EmojiScatter.seed(for: room.id)
        BubbleAppearance.gradient(index: room.paletteIndex, dark: colorScheme == .dark)
            .overlay {
                // One drawing surface rather than a view per emoji, with one blurred layer per depth.
                Canvas { context, size in
                    let stamps = EmojiScatter.stamps(in: size, seed: seed)
                    for (index, depth) in Self.depths.enumerated() {
                        let inDepth = stamps.filter { Self.depthIndex(for: $0.size) == index }
                        guard !inDepth.isEmpty else { continue }
                        // Resolved once per size, at that size, so emoji are never scaled up blurry.
                        let emoji = context.resolve(Text(room.emoji).font(.system(size: depth.size)))
                        context.drawLayer { layer in
                            layer.addFilter(.blur(radius: depth.blur))
                            layer.opacity = depth.opacity
                            for stamp in inDepth {
                                var stampContext = layer
                                stampContext.translateBy(x: stamp.center.x, y: stamp.center.y)
                                stampContext.rotate(by: .degrees(stamp.rotationDegrees))
                                stampContext.draw(emoji, at: .zero)
                            }
                        }
                    }
                }
                // Over the finished picture, so the depths soften together; the color stays as is.
                .blur(radius: isConnected ? Self.connectedBlur : 0)
                .animation(Motion.gentle(reduceMotion: reduceMotion), value: isConnected)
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

#Preview("Connected") {
    RoomBackground(room: Room.fixtures(count: 1)[0], isConnected: true)
}

#Preview("Connected, dark") {
    RoomBackground(room: Room.fixtures(count: 4)[3], isConnected: true)
        .preferredColorScheme(.dark)
}

#Preview("Landscape") {
    RoomBackground(room: Room.fixtures(count: 6)[5])
        .frame(width: 874, height: 402)
}
#endif

#endif
