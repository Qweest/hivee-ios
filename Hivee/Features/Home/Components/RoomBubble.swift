#if os(iOS)
import SwiftUI

struct RoomBubble: View {
    let room: Room?
    /// Source for the room's zoom transition; nil disables it (previews, Reduce Motion).
    var transitionNamespace: Namespace.ID? = nil
    /// Opens the room, or adds one for the Add bubble.
    let action: () -> Void
    @State private var addTaps = 0
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let room {
            Button(action: action) {
                RoomAvatar(room: room, diameter: BubbleMetrics.diameter)
                    .roomTransitionSource(room, namespace: transitionNamespace, colorScheme: colorScheme)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(room.name), \(room.emoji)")
            .accessibilityHint("Opens the room")
            .accessibilityIdentifier("room-\(room.id.uuidString)")
        } else {
            Button {
                addTaps += 1
                action()
            } label: {
                addLabel
            }
            .buttonStyle(.plain)
            .sensoryFeedback(BubbleAppearance.addFeedback, trigger: addTaps)
            .accessibilityLabel("Add room")
            .accessibilityHint("Adds a room")
            .accessibilityIdentifier("add-room")
        }
    }

    @ViewBuilder
    private var addLabel: some View {
        if #available(iOS 26, *) {
            plusLabel.glassEffect(.regular.interactive(), in: .circle)
        } else {
            plusLabel.background(.regularMaterial, in: Circle())
        }
    }

    private var plusLabel: some View {
        Image(systemName: "plus")
            .font(.system(size: BubbleMetrics.addSymbolSize, weight: .medium))
            .foregroundStyle(.primary)
            .frame(width: BubbleMetrics.addDiameter, height: BubbleMetrics.addDiameter)
            .contentShape(Circle())
    }
}

private extension View {
    /// The zoom transition starts from, and returns to, the circular bubble.
    @ViewBuilder
    func roomTransitionSource(_ room: Room, namespace: Namespace.ID?, colorScheme: ColorScheme) -> some View {
        if let namespace {
            matchedTransitionSource(id: room.id, in: namespace) { source in
                source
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
