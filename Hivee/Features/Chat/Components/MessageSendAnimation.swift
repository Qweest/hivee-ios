#if os(iOS)
import SwiftUI

enum MessageSendAnimation {
    static let speed = 1.0
    static let spring = Animation.spring(response: 0.42, dampingFraction: 0.86).speed(speed)
    static let composer = Animation.smooth(duration: 0.3).speed(speed)
    static let coordinateSpace = "chat-send-animation"

    static func delay(_ seconds: Double) -> UInt64 {
        UInt64(seconds / speed * 1_000_000_000)
    }
}

struct MessageSendFlight {
    let message: ChatMessage
    let origin: CGRect
}

struct MessageSendDestination {
    let bounds: Anchor<CGRect>
    let layoutSize: CGSize
}

struct MessageSendTarget: PreferenceKey {
    static var defaultValue: [UUID: MessageSendDestination] = [:]
    static func reduce(value: inout [UUID: MessageSendDestination], nextValue: () -> [UUID: MessageSendDestination]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

/// A short-lived, noninteractive copy; the real row keeps its final layout space.
struct FlyingMessageBubble: View {
    let flight: MessageSendFlight
    let destination: CGRect
    let layoutSize: CGSize
    let finished: () -> Void
    @State private var progress: CGFloat = 0

    var body: some View {
        let origin = flight.origin
        // Input text starts 16 points in; bubble text starts 14 points in.
        let startX = origin.minX + 16 - 14 + layoutSize.width / 2
        MessageBubbleSurface(message: flight.message, fillsFrame: true)
            // Entrance transforms affect the resolved anchor, not the text's layout size.
            .frame(width: layoutSize.width, height: layoutSize.height, alignment: .topLeading)
            .clipped()
            .scaleEffect(interpolate(0.94, 1), anchor: .topLeading)
            .position(x: interpolate(startX, destination.midX),
                      y: interpolate(origin.midY, destination.midY))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                await Task.yield()
                guard !Task.isCancelled else { return }
                withAnimation(MessageSendAnimation.spring, completionCriteria: .removed) {
                    progress = 1
                } completion: {
                    finished()
                }
            }
    }

    private func interpolate(_ start: CGFloat, _ end: CGFloat) -> CGFloat {
        start + (end - start) * progress
    }
}

#endif
