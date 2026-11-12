#if os(iOS)
import SwiftUI

struct RoomBubble: View {
    let room: Room?
    /// Nil for room bubbles, which have no destination.
    let action: (() -> Void)?
    @State private var addTaps = 0

    var body: some View {
        if let room {
            // Not a button: rooms cannot be opened, so they are announced as images.
            RoomAvatar(room: room, diameter: BubbleMetrics.diameter)
                .accessibilityElement()
                .accessibilityLabel("\(room.name), \(room.emoji)")
                .accessibilityAddTraits(.isImage)
                .accessibilityIdentifier("room-\(room.id.uuidString)")
        } else {
            Button {
                addTaps += 1
                action?()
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

#if DEBUG
private struct RoomBubblePreviewGallery: View {
    var body: some View {
        let rooms = Room.fixtures(count: 2)
        VStack(spacing: 24) {
            HStack(spacing: BubbleMetrics.spacing) {
                RoomBubble(room: nil) {}
                RoomBubble(room: rooms[0], action: nil)
            }
            HStack(spacing: BubbleMetrics.spacing) {
                // Edge-shrunk and pinned Add sizes, as they appear while panning.
                RoomBubble(room: rooms[1], action: nil).scaleEffect(BubbleMetrics.minimumScale)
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
