#if os(iOS)
import SwiftUI

/// The room's color, scattered with its emoji unless the room turns them off, at random sizes, with depth: the small emojis read
/// as far away (most blurred and faintest), the large ones as near (sharpest and strongest), and
/// near ones are drawn over far ones. Once the room is connected, the whole emoji picture goes a
/// little further out of focus and steps back, easing in when it connects, so the conversation
/// stands in front. The picture is drawn larger than the screen so it still fills it once it has
/// stepped back. With the room's solid overlay on, black (dark mode) or white (light mode) covers
/// it all but the top, which fades from clear.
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
    /// How far the emoji picture steps back once the room is connected. It is drawn this much
    /// larger than the screen, so stepped back it fills the screen exactly.
    private static let connectedScale: CGFloat = 0.9
    /// How far down the solid overlay, clear at the top, becomes fully solid, as a share of the
    /// screen's height.
    private static let overlaySolidFrom: CGFloat = 0.3

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.room.id == rhs.room.id && lhs.room.emoji == rhs.room.emoji && lhs.room.paletteIndex == rhs.room.paletteIndex
            && lhs.room.showsBackgroundEmoji == rhs.room.showsBackgroundEmoji
            && lhs.room.showsSolidOverlay == rhs.room.showsSolidOverlay && lhs.isConnected == rhs.isConnected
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
        BubbleAppearance.gradient(index: room.paletteIndex, dark: colorScheme == .dark)
            .overlay {
                GeometryReader { proxy in
                    emoji
                        .frame(width: proxy.size.width / Self.connectedScale,
                               height: proxy.size.height / Self.connectedScale)
                        // Over the finished picture, so the depths soften together; the color stays as is.
                        .blur(radius: isConnected ? Self.connectedBlur : 0)
                        // Stepping back is motion, so Reduce Motion keeps only the softening.
                        .scaleEffect(isConnected && !reduceMotion ? Self.connectedScale : 1)
                        .animation(Motion.gentle(reduceMotion: reduceMotion), value: isConnected)
                        .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                        // Turned off, the emoji fade away and leave the color alone.
                        .opacity(room.showsBackgroundEmoji ? 1 : 0)
                        .animation(Motion.gentle(reduceMotion: reduceMotion), value: room.showsBackgroundEmoji)
                }
            }
            .overlay {
                LinearGradient(stops: [.init(color: overlayColor.opacity(0), location: 0),
                                       .init(color: overlayColor, location: Self.overlaySolidFrom)],
                               startPoint: .top, endPoint: .bottom)
                    .opacity(room.showsSolidOverlay ? 1 : 0)
                    .animation(Motion.gentle(reduceMotion: reduceMotion), value: room.showsSolidOverlay)
            }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var overlayColor: Color { colorScheme == .dark ? .black : .white }

    /// The emoji, scattered over whatever size it is given.
    private var emoji: some View {
        let seed = EmojiScatter.seed(for: room.id)
        // One drawing surface rather than a view per emoji, with one blurred layer per depth.
        return Canvas { context, size in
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
    }
}

#if DEBUG
/// Before and after the other person joins, and connected with the solid overlay, side by side.
struct RoomBackgroundGallery: View {
    var body: some View {
        let room = Room.fixtures(count: 1)[0]
        HStack(spacing: 0) {
            RoomBackground(room: room)
            RoomBackground(room: room, isConnected: true)
            RoomBackground(room: room.edited(showsSolidOverlay: true), isConnected: true)
        }
        .ignoresSafeArea()
    }
}

#Preview("Waiting, connected, overlay") { RoomBackgroundGallery() }
#Preview("Dark, large text", traits: .darkLargeText()) { RoomBackgroundGallery() }
#endif

#endif
