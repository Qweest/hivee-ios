#if os(iOS)
import SwiftUI

struct RoomBubble: View {
    let room: Room?
    /// Nil for room bubbles, which have no destination.
    let action: (() -> Void)?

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
                BubbleAppearance.tapFeedback()
                action?()
            } label: {
                addLabel
            }
            .buttonStyle(.plain)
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

#endif
