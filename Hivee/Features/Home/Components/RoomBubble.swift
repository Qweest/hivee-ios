#if os(iOS)
import SwiftUI

/// Compared by what it shows, not by its action, so the field can redraw every bubble's position,
/// size and fade on each scroll frame without SwiftUI re-checking what is inside each bubble. The
/// action only opens the room it was built with, or adds one, so an older copy acts the same.
struct RoomBubble: View, Equatable {
    let room: Room?
    /// Unread messages, shown as a badge on the bubble's rim; zero shows none.
    var unreadCount = 0
    /// Source for the room's zoom transition; nil disables it (previews, Reduce Motion).
    var transitionNamespace: Namespace.ID? = nil
    /// Opens the room, or adds one for the Add bubble.
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.room == rhs.room && lhs.unreadCount == rhs.unreadCount && lhs.transitionNamespace == rhs.transitionNamespace
    }

    var body: some View {
        if let room {
            Button(action: action) {
                RoomAvatar(room: room, diameter: BubbleMetrics.diameter)
                    .roomTransitionSource(room, namespace: transitionNamespace, colorScheme: colorScheme)
                    // Outside the zoom's source, so the room grows out of the bubble alone.
                    .overlay { UnreadBadge(count: unreadCount).offset(x: Self.badgeOffset, y: -Self.badgeOffset) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel(for: room))
            .accessibilityHint("Opens the room")
            .accessibilityIdentifier("room-\(room.id.uuidString)")
        } else {
            AddButton(action: action)
        }
    }

    /// The badge sits on the rim at the top-trailing diagonal.
    private static let badgeOffset = BubbleMetrics.diameter / 2 * cos(.pi / 4)

    private func accessibilityLabel(for room: Room) -> String {
        let label = "\(room.name), \(room.emoji)"
        switch unreadCount {
        case 0: return label
        case 1: return label + ", 1 unread message"
        default: return label + ", \(unreadCount) unread messages"
        }
    }
}

/// Add, with the soft haptic on each completed tap; only Add needs the tap count behind it.
private struct AddButton: View {
    let action: () -> Void
    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            plusLabel.glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(BubbleAppearance.addFeedback, trigger: taps)
        .accessibilityLabel("Add room")
        .accessibilityHint("Adds a room")
        .accessibilityIdentifier("add-room")
    }

    private var plusLabel: some View {
        Image(systemName: "plus")
            .font(.system(size: BubbleMetrics.addSymbolSize, weight: .medium))
            .foregroundStyle(.primary)
            .frame(width: BubbleMetrics.addDiameter, height: BubbleMetrics.addDiameter)
            .contentShape(Circle())
    }
}


/// The number of unread messages, up to 99+, in white on a red capsule ringed with the
/// background color, like an app icon badge. It springs in from nothing and the number rolls as it
/// changes; with Reduce Motion it fades instead.
private struct UnreadBadge: View {
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let minSize: CGFloat = 28
        static let horizontalPadding: CGFloat = 7
        static let ring: CGFloat = 3
        static let maxCount = 99
    }

    var body: some View {
        ZStack {
            if count > 0 {
                Text(count > Metrics.maxCount ? "\(Metrics.maxCount)+" : "\(count)")
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .contentTransition(.numericText(value: Double(count)))
                    .padding(.horizontal, Metrics.horizontalPadding)
                    .frame(minWidth: Metrics.minSize, minHeight: Metrics.minSize)
                    .background(Color(uiColor: .systemRed), in: .capsule)
                    .padding(Metrics.ring)
                    .background(Color(uiColor: .systemBackground), in: .capsule)
                    .transition(reduceMotion ? .opacity : .scale)
            }
        }
        // The bubble keeps its size at every text size; the badge grows only so far with it.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .animation(Motion.spring(reduceMotion: reduceMotion), value: count)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private extension View {
    /// The zoom transition starts from, and returns to, the circular bubble.
    @ViewBuilder
    func roomTransitionSource(_ room: Room, namespace: Namespace.ID?, colorScheme: ColorScheme) -> some View {
        if let namespace {
            matchedTransitionSource(id: room.id, in: namespace) { source in
                source
                    // The zoom's source takes only a solid color; the bubble's gradient is drawn above it.
                    .background(BubbleAppearance.color(index: room.paletteIndex, dark: colorScheme == .dark))
                    // Only rounded rectangles are supported; half the diameter makes a circle.
                    .clipShape(RoundedRectangle(cornerRadius: BubbleMetrics.diameter / 2, style: .circular))
            }
        } else {
            self
        }
    }
}

#if DEBUG
private struct RoomBubblePreviewGallery: View {
    var body: some View {
        let rooms = Room.fixtures(count: 2)
        VStack(spacing: 24) {
            HStack(spacing: BubbleMetrics.spacing) {
                RoomBubble(room: nil) {}
                RoomBubble(room: rooms[0]) {}
            }
            // Unread badges: one, two digits and capped.
            HStack(spacing: BubbleMetrics.spacing / 2) {
                RoomBubble(room: rooms[0], unreadCount: 1) {}.scaleEffect(0.6).frame(width: 84, height: 84)
                RoomBubble(room: rooms[1], unreadCount: 12) {}.scaleEffect(0.6).frame(width: 84, height: 84)
                RoomBubble(room: rooms[0], unreadCount: 150) {}.scaleEffect(0.6).frame(width: 84, height: 84)
            }
            HStack(spacing: BubbleMetrics.spacing) {
                // Edge-shrunk and pinned Add sizes, as they appear while panning.
                RoomBubble(room: rooms[1]) {}.scaleEffect(BubbleMetrics.minimumScale)
                RoomBubble(room: nil) {}
                    .scaleEffect(BubbleMetrics.stickyAddDiameter / BubbleMetrics.addDiameter)
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // A busy backdrop makes the Add glass/material visible.
        .background(LinearGradient(colors: [.orange, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
    }
}

#Preview("Add and room bubbles") { RoomBubblePreviewGallery() }

#Preview("Dark") {
    RoomBubblePreviewGallery().preferredColorScheme(.dark)
}

#Preview("Large type") {
    // Bubble artwork uses fixed sizes; check it stays intact at accessibility text sizes.
    RoomBubblePreviewGallery().environment(\.dynamicTypeSize, .accessibility3)
}
#endif

#endif
