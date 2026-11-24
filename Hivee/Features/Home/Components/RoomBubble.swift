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
    /// Home is being edited: activating the bubble only ends editing, and VoiceOver says so.
    var isEditing = false
    /// Opens the room, or adds one for the Add bubble.
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.room == rhs.room && lhs.unreadCount == rhs.unreadCount && lhs.transitionNamespace == rhs.transitionNamespace
            && lhs.isEditing == rhs.isEditing
    }

    var body: some View {
        if let room {
            Button(action: action) {
                RoomAvatar(room: room, diameter: BubbleMetrics.diameter)
                    .roomTransitionSource(room, namespace: transitionNamespace, colorScheme: colorScheme)
                    // Under the badge, so a press darkens the bubble but not its badge.
                    .overlay { BubblePressShade() }
                    // Outside the zoom's source, so the room grows out of the bubble alone.
                    .overlay {
                        UnreadBadge(count: unreadCount)
                            .offset(x: BubbleMetrics.badgeOffset.width, y: BubbleMetrics.badgeOffset.height)
                    }
            }
            .buttonStyle(BubblePressStyle())
            .accessibilityLabel(accessibilityLabel(for: room))
            .accessibilityHint(isEditing ? "Ends editing" : "Opens the room")
            .accessibilityIdentifier("room-\(room.id.uuidString)")
        } else {
            AddButton(isEditing: isEditing, action: action)
        }
    }


    private func accessibilityLabel(for room: Room) -> String {
        let label = "\(room.name), \(room.emoji)"
        switch unreadCount {
        case 0: return label
        case 1: return label + ", 1 unread message"
        default: return label + ", \(unreadCount) unread messages"
        }
    }
}

/// A room bubble springs a little smaller and slightly darker when a finger lands on it, and springs
/// back when the finger lifts or a scroll cancels the press, like an icon on the Home Screen. Only
/// the drawing changes; the button keeps the system's tap, cancel and accessibility behavior. With
/// Reduce Motion it only darkens.
private struct BubblePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        BubblePressEffect(isPressed: configuration.isPressed) { configuration.label }
    }
}

/// Scales its content while pressed and tells it so, for `BubblePressShade` inside.
private struct BubblePressEffect<Content: View>: View {
    let isPressed: Bool
    @ViewBuilder let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Pressed from outside, as in a preview of the pressed state.
    @Environment(\.isBubblePressed) private var pressedOutside

    var body: some View {
        content
            .environment(\.isBubblePressed, isPressed || pressedOutside)
            .scaleEffect(isPressed && !reduceMotion ? BubbleAppearance.pressedScale : 1)
            .animation(Motion.spring(reduceMotion: reduceMotion), value: isPressed)
    }
}

/// The darkening over a pressed bubble.
private struct BubblePressShade: View {
    @Environment(\.isBubblePressed) private var isPressed

    var body: some View {
        Circle()
            .fill(.black.opacity(isPressed ? BubbleAppearance.pressedDarkening : 0))
            .allowsHitTesting(false)
    }
}

extension EnvironmentValues {
    /// A finger is on the bubble.
    @Entry var isBubblePressed = false
}

/// Add, with the soft haptic on each completed tap; only Add needs the tap count behind it.
private struct AddButton: View {
    let isEditing: Bool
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
        .accessibilityHint(isEditing ? "Ends editing" : "Adds a room")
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


/// The number of unread messages, up to 99+, as a red rim badge, shown while there are any. It
/// grows in and shrinks away with the rim badge, and the number rolls as it changes.
private struct UnreadBadge: View {
    let count: Int
    /// The last count above zero, shown while the badge shrinks away so it doesn't read "0".
    @State private var lastCount = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let maxCount = 99

    var body: some View {
        let shown = count > 0 ? count : lastCount
        RimBadge(fill: Color(uiColor: .systemRed), isShown: count > 0) {
            Text(shown > Self.maxCount ? "\(Self.maxCount)+" : "\(shown)")
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(shown)))
        }
        .animation(Motion.spring(reduceMotion: reduceMotion), value: shown)
        .onChange(of: count, initial: true) { _, count in
            if count > 0 { lastCount = count }
        }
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
            // At rest and pressed.
            HStack(spacing: BubbleMetrics.spacing) {
                BubblePressEffect(isPressed: false) { RoomBubble(room: rooms[1], unreadCount: 3) {} }
                BubblePressEffect(isPressed: true) { RoomBubble(room: rooms[1], unreadCount: 3) {} }
            }
            .scaleEffect(0.6)
            .frame(height: 84)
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
