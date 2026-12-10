#if os(iOS)
import SwiftUI

/// The room's color, scattered with its emoji unless the room shows only its color, at random sizes, with depth: the small emojis read
/// as far away (most blurred and faintest), the large ones as near (sharpest and strongest), and
/// near ones are drawn over far ones. Once the room is connected, the whole emoji picture goes a
/// little further out of focus and steps back, easing in when it connects, so the conversation
/// stands in front. The picture is drawn larger than the screen so it still fills it once it has
/// stepped back. With the overlay background, black (dark mode) or white (light mode) covers it all
/// but the top, which fades from clear, and the color itself turns black or white a little higher,
/// under the emoji.
/// Compared by what it draws, so renaming the room, letter by letter, does not redraw the blurred
/// emoji.
struct RoomBackground: View, Equatable {
    let room: Room
    /// The room has a conversation in front of the background.
    var isConnected = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The extra blur over every depth once the room is connected. The overlay background leaves
    /// it off, so the few emoji its clear top shows stay a little sharper.
    private static let connectedBlur: CGFloat = 2
    /// How far the emoji picture steps back once the room is connected. It is drawn this much
    /// larger than the screen, so stepped back it fills the screen exactly.
    private static let connectedScale: CGFloat = 0.9
    /// How strong the overlay is at the top edge, and how far down it becomes fully solid, as a
    /// share of the screen's height.
    private static let overlayTopOpacity: Double = 0.5
    private static let overlaySolidFrom: CGFloat = 0.4
    /// With the overlay, the color itself also turns to the overlay's color under the emoji,
    /// reaching it this far down (higher than the overlay), so the lowest emoji it shows sit on
    /// black or white rather than on the room's color.
    private static let colorSolidFrom: CGFloat = 0.2

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.room.id == rhs.room.id && lhs.room.emoji == rhs.room.emoji && lhs.room.paletteIndex == rhs.room.paletteIndex
            && lhs.room.background == rhs.room.background && lhs.isConnected == rhs.isConnected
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
            .overlay { overlayFade(solidFrom: Self.colorSolidFrom) }
            .overlay {
                GeometryReader { proxy in
                    emoji
                        .frame(width: proxy.size.width / Self.connectedScale,
                               height: proxy.size.height / Self.connectedScale)
                        // Over the finished picture, so the depths soften together; the color stays as is.
                        .blur(radius: isConnected && !room.background.showsOverlay ? Self.connectedBlur : 0)
                        // Stepping back is motion, so Reduce Motion keeps only the softening.
                        .scaleEffect(isConnected && !reduceMotion ? Self.connectedScale : 1)
                        .animation(Motion.gentle(reduceMotion: reduceMotion), value: isConnected)
                        .animation(Motion.gentle(reduceMotion: reduceMotion), value: room.background.showsOverlay)
                        .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                        // With the color alone, the emoji fade away.
                        .opacity(room.background.showsEmoji ? 1 : 0)
                        .animation(Motion.gentle(reduceMotion: reduceMotion), value: room.background.showsEmoji)
                }
            }
            .overlay { overlayFade(from: Self.overlayTopOpacity, solidFrom: Self.overlaySolidFrom) }
            .clipped()
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var overlayColor: Color { colorScheme == .dark ? .black : .white }

    /// Black or white, at `topOpacity` at the top and solid from `solidFrom` of the way down;
    /// shown, on the gentle fade, only with the overlay background.
    private func overlayFade(from topOpacity: Double = 0, solidFrom: CGFloat) -> some View {
        LinearGradient(stops: [.init(color: overlayColor.opacity(topOpacity), location: 0),
                               .init(color: overlayColor, location: solidFrom)],
                       startPoint: .top, endPoint: .bottom)
            .opacity(room.background.showsOverlay ? 1 : 0)
            .animation(Motion.gentle(reduceMotion: reduceMotion), value: room.background.showsOverlay)
    }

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
/// Waiting for the other person, then connected with each background, side by side.
struct RoomBackgroundGallery: View {
    var body: some View {
        let room = Room.fixtures(count: 1)[0]
        HStack(spacing: 0) {
            RoomBackground(room: room)
            ForEach(Room.Background.allCases, id: \.self) { background in
                RoomBackground(room: room.edited(background: background), isConnected: true)
            }
        }
        .ignoresSafeArea()
    }
}

#Preview("Waiting, then each background") { RoomBackgroundGallery() }
#Preview("Dark, large text", traits: .darkLargeText()) { RoomBackgroundGallery() }
#endif

#endif
