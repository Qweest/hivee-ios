#if os(iOS)
import SwiftUI

/// Invitation and conversation share the native room navigation shell.
struct ChatView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .headline) private var headerExtension = 66.0
    let room: Room
    let conversation: Conversation
    var connectionState: InvitationPresentation = .connected
    var loadHistory: () async -> UUID? = { nil }
    var visibleMessages: (Set<UUID>) -> Void = { _ in }
    var deleteRoom: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flight: MessageSendFlight?
    @State private var confirmsDeletion = false

    var body: some View {
        ZStack {
            BubbleAppearance.color(index: room.paletteIndex, dark: colorScheme == .dark)
                .overlay { RoomEmojiBackground(room: room).blur(radius: 2) }
                .ignoresSafeArea()
            if connectionState != .connected {
                InvitationDetailsView(state: connectionState)
                    .transition(.opacity)
            } else {
                MessageHistory(conversation: conversation, inFlightMessageID: flight?.message.id,
                               loadHistory: loadHistory, visibleMessages: visibleMessages)
                    .transition(.opacity)
            }
        }
            .overlayPreferenceValue(MessageSendTarget.self) { targets in
                GeometryReader { geometry in
                    if let flight, let target = targets[flight.message.id] {
                        let offset = geometry.frame(in: .named(MessageSendAnimation.coordinateSpace)).origin
                        let localFlight = MessageSendFlight(message: flight.message,
                                                            origin: flight.origin.offsetBy(dx: -offset.x, dy: -offset.y))
                        FlyingMessageBubble(flight: localFlight, destination: geometry[target.bounds],
                                            layoutSize: target.layoutSize) {
                            if self.flight?.message.id == flight.message.id { self.flight = nil }
                        }
                        .id(flight.message.id)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            // Inset content is above the history's flight overlay, so the bubble emerges behind it.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if connectionState == .connected {
                    MessageComposer(conversation: conversation, onSend: send)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    RoomNavigationTitle(room: room)
                        .frame(height: 44, alignment: room.photo == nil ? .center : .top)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            confirmsDeletion = true
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("Room options")
                    .accessibilityIdentifier("chat-room-options")
                }
            }
            .alert("Delete room?", isPresented: $confirmsDeletion) {
                Button("Delete", role: .destructive, action: deleteRoom)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This room and its messages will be deleted from this device.")
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear.frame(height: room.photo == nil ? 0 : headerExtension)
                    .allowsHitTesting(false)
            }
            .accessibilityIdentifier("chat-screen")
            .coordinateSpace(name: MessageSendAnimation.coordinateSpace)
            .animation(reduceMotion ? .easeOut(duration: 0.15) : .smooth(duration: 0.35),
                       value: connectionState == .connected)
            .task(id: flight?.message.id) {
                guard flight != nil else { return }
                // Always reveal the row even if its lazy destination never becomes visible.
                do { try await Task.sleep(nanoseconds: MessageSendAnimation.delay(1)) } catch { return }
                flight = nil
            }
            .onDisappear { flight = nil }
    }

    private func send(from frame: CGRect) {
        guard connectionState == .connected else { return }
        Task {
            guard let message = await conversation.send() else { return }
            startFlight(message: message, from: frame)
        }
    }

    private func startFlight(message: ChatMessage, from frame: CGRect) {
        // Rapid sends interrupt the previous flight and reveal its real row immediately.
        if !reduceMotion, frame.width > 0, frame.height > 0 {
            flight = MessageSendFlight(message: message, origin: frame)
        } else {
            flight = nil
        }
    }
}

private struct RoomNavigationTitle: View {
    let room: Room
    @ScaledMetric(relativeTo: .headline) private var avatarDiameter = 88.0

    var body: some View {
        VStack(spacing: room.photo == nil ? 0 : -10) {
            if room.photo != nil {
                RoomAvatar(room: room, diameter: avatarDiameter)
                    .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 4)
                    .zIndex(0)
            }
            glassTitle
                .zIndex(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(room.name)
    }

    private var title: some View {
        Text(room.name)
            .font(.headline)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
    }

    @ViewBuilder
    private var glassTitle: some View {
        if #available(iOS 26, *) {
            title.glassEffect(.regular.interactive(), in: .capsule)
        } else {
            title.background(.regularMaterial, in: Capsule())
        }
    }
}

/// A single decorative drawing surface, with stable room-specific scatter.
private struct RoomEmojiBackground: View {
    let room: Room

    private enum Metrics {
        static let densitySpacing: CGFloat = 130
        static let minimumDistance: CGFloat = 90
        static let emojiSize: CGFloat = 54
        static let opacity = 0.10
        static let rotationDegrees = 55.0
    }

    var body: some View {
        Canvas { context, size in
            let emoji = context.resolve(Text(room.emoji).font(.system(size: Metrics.emojiSize)))
            let seed = room.id.uuidString.utf8.reduce(UInt64(14695981039346656037)) {
                ($0 ^ UInt64($1)) &* 1099511628211
            }
            let count = max(0, Int(size.width * size.height / (Metrics.densitySpacing * Metrics.densitySpacing)))
            var points: [CGPoint] = []
            // Rejection sampling removes rows/columns while keeping rotated stamps apart.
            // A bounded attempt count avoids excessive work on unusual viewport sizes.
            for attempt in 0..<(count * 30) {
                guard points.count < count else { break }
                let cell = UInt64(attempt)
                let point = CGPoint(
                    x: CGFloat(Self.random(seed: seed, cell: cell, channel: 0)) * size.width,
                    y: CGFloat(Self.random(seed: seed, cell: cell, channel: 1)) * size.height)
                guard points.allSatisfy({ hypot($0.x - point.x, $0.y - point.y) >= Metrics.minimumDistance }) else { continue }
                points.append(point)
                let angle = (Self.random(seed: seed, cell: cell, channel: 2) - 0.5) * 2 * Metrics.rotationDegrees
                var stamp = context
                stamp.opacity = Metrics.opacity
                stamp.translateBy(x: point.x, y: point.y)
                stamp.rotate(by: .degrees(angle))
                stamp.draw(emoji, at: .zero)
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func random(seed: UInt64, cell: UInt64, channel: UInt64) -> Double {
        var value = seed &+ cell &* 0x9E3779B97F4A7C15 &+ channel &* 0xD1B54A32D192ED03
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        value ^= value >> 31
        return Double(value >> 11) / Double(UInt64(1) << 53)
    }
}

#if DEBUG
#Preview {
    NavigationStack {
        ChatView(room: Room.fixtures(count: 1)[0],
                         conversation: DemoConversationFactory.make())
    }
}

#Preview("Dark") {
    NavigationStack {
        ChatView(room: Room.fixtures(count: 3)[2],
                         conversation: DemoConversationFactory.make())
    }
    .preferredColorScheme(.dark)
}

#Preview("Empty") {
    NavigationStack {
        ChatView(room: Room.fixtures(count: 1)[0], conversation: DemoConversationFactory.make(populated: false))
    }
}

#Preview("Loading") {
    NavigationStack {
        ChatView(room: Room.fixtures(count: 1)[0],
                 conversation: DemoConversationFactory.make(populated: false),
                 connectionState: .creating)
    }
}

#Preview("Large text") {
    NavigationStack {
        ChatView(room: Room.fixtures(count: 1)[0],
                         conversation: DemoConversationFactory.make())
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}

#endif

#endif
