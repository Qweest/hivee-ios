#if os(iOS)
import SwiftUI

struct RoomBubble: View {
    let room: Room?
    let action: () -> Void

    var body: some View {
        Button {
            BubbleAppearance.tapFeedback()
            action()
        } label: {
            if let room {
                RoomAvatar(room: room, diameter: BubbleMetrics.diameter)
            } else {
                addLabel
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(room.map { "\($0.name), \($0.emoji)" } ?? "Add room")
        .accessibilityHint(room == nil ? "Adds a mock room" : "Opens room")
        .accessibilityIdentifier(room.map { "room-\($0.id.uuidString)" } ?? "add-room")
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
