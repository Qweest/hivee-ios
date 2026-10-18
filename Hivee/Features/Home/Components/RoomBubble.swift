#if os(iOS)
import SwiftUI

struct RoomBubble: View {
    let room: Room?
    var unreadCount = 0
    var transitionNamespace: Namespace.ID? = nil
    @Environment(\.colorScheme) private var colorScheme
    let action: () -> Void
    @ScaledMetric(relativeTo: .caption2) private var badgeDiameter = 22.0

    var body: some View {
        Button {
            BubbleAppearance.tapFeedback()
            action()
        } label: {
            if let room {
                RoomAvatar(room: room, diameter: BubbleMetrics.diameter)
                    .roomTransitionSource(room, namespace: transitionNamespace, colorScheme: colorScheme)
                    .overlay(alignment: .topTrailing) {
                        if unreadCount > 0 {
                            Text(unreadCount > 99 ? "99+" : String(unreadCount))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white)
                                .fixedSize()
                                .padding(.horizontal, 5)
                                .frame(minWidth: badgeDiameter, minHeight: badgeDiameter)
                                .background(.red, in: Capsule())
                                .padding(8)
                                .accessibilityHidden(true)
                        }
                    }
            } else {
                addLabel
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(room.map { "\($0.name), \($0.emoji)" } ?? "Add room")
        .accessibilityValue(unreadCount == 0 ? "" : unreadCount == 1 ? "1 unread message" : "\(unreadCount) unread messages")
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

private extension View {
    @ViewBuilder
    func roomTransitionSource(_ room: Room?, namespace: Namespace.ID?,
                              colorScheme: ColorScheme) -> some View {
        if #available(iOS 18, *), let namespace, let room {
            matchedTransitionSource(id: room.id, in: namespace) { source in
                source
                    .background(BubbleAppearance.color(index: room.paletteIndex, dark: colorScheme == .dark))
                    .clipShape(RoundedRectangle(cornerRadius: BubbleMetrics.diameter / 2, style: .circular))
            }
        } else {
            self
        }
    }
}

#if DEBUG
#Preview("Unread badges") {
    HStack {
        RoomBubble(room: Room.fixtures(count: 2)[0], unreadCount: 3) {}
        RoomBubble(room: Room.fixtures(count: 2)[1], unreadCount: 123) {}
    }
    .padding()
}
#endif

#endif
