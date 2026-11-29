#if os(iOS)
import SwiftUI

/// The wobble of a room bubble while Home is being edited, like app icons on the Home Screen: a
/// quick tilt back and forth with a small drift, each bubble at its own pace and phase so the
/// field moves together but never in step. It eases in when editing starts and settles back to
/// rest when it ends. With Reduce Motion the bubbles stay still.
struct BubbleWobble: ViewModifier {
    let isActive: Bool
    /// Picks this bubble's own pace and phase; the same room always wobbles the same way.
    let seed: UUID
    let reduceMotion: Bool
    /// When this bubble started wobbling; nil until the update after editing starts, so its first
    /// frame is drawn at rest rather than as if it had been wobbling since it appeared.
    @State private var start: Date?

    func body(content: Content) -> some View {
        let wobbles = isActive && !reduceMotion
        TimelineView(.animation(paused: !wobbles)) { context in
            let time = start.map { context.date.timeIntervalSince($0) } ?? 0
            let pose = wobbles ? Self.pose(at: time, style: Style(seed: seed)) : .rest
            content
                .rotationEffect(.degrees(pose.degrees))
                .offset(x: pose.offset.width, y: pose.offset.height)
        }
        // Only settling animates: while wobbling, each frame sets the pose directly.
        .animation(wobbles ? nil : Motion.gentle(reduceMotion: reduceMotion), value: wobbles)
        .onChange(of: wobbles, initial: true) { _, wobbles in
            start = wobbles ? .now : nil
        }
    }

    struct Pose: Equatable {
        var degrees: Double
        var offset: CGSize
        static let rest = Pose(degrees: 0, offset: .zero)
    }

    /// One bubble's wobble, drawn from its seed within the ranges in `BubbleAppearance`.
    struct Style: Equatable {
        let degrees: Double
        let period: Double
        let phase: Double
        let drift: Double
        let driftPeriod: Double
        let driftPhase: Double

        init(seed: UUID) {
            var generator = SeededGenerator(seed: seed)
            let tuning = BubbleAppearance.Wobble.self
            degrees = Double.random(in: tuning.degrees, using: &generator)
            period = Double.random(in: tuning.period, using: &generator)
            phase = Double.random(in: 0..<(2 * .pi), using: &generator)
            drift = Double.random(in: tuning.drift, using: &generator)
            driftPeriod = Double.random(in: tuning.driftPeriod, using: &generator)
            driftPhase = Double.random(in: 0..<(2 * .pi), using: &generator)
        }
    }

    /// Where a bubble is `time` seconds into editing: a tilt and a small loop around its place,
    /// growing to full size over the first moment so it starts from rest.
    static func pose(at time: TimeInterval, style: Style) -> Pose {
        let rampIn = BubbleAppearance.Wobble.rampIn
        let progress = min(1, max(0, time / rampIn))
        let envelope = progress * progress * (3 - 2 * progress)
        let tilt = sin(2 * .pi * time / style.period + style.phase)
        let drift = 2 * .pi * time / style.driftPeriod + style.driftPhase
        return Pose(degrees: envelope * style.degrees * tilt,
                    offset: CGSize(width: envelope * style.drift * cos(drift),
                                   height: envelope * style.drift * sin(drift)))
    }
}

/// SplitMix64 seeded from a room's id, so its wobble is the same on every launch.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UUID) {
        let bytes = withUnsafeBytes(of: seed.uuid) { Array($0) }
        state = bytes.prefix(8).reduce(0) { $0 << 8 | UInt64($1) } ^ bytes.suffix(8).reduce(0) { $0 << 8 | UInt64($1) }
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension View {
    func bubbleWobble(_ isActive: Bool, seed: UUID, reduceMotion: Bool) -> some View {
        modifier(BubbleWobble(isActive: isActive, seed: seed, reduceMotion: reduceMotion))
    }
}

#if DEBUG
/// Four bubbles wobbling, then one with Reduce Motion, which stays still.
struct BubbleWobbleGallery: View {
    var body: some View {
        let rooms = Room.fixtures(count: 5)
        VStack(spacing: BubbleMetrics.spacing) {
            HStack(spacing: BubbleMetrics.spacing) {
                ForEach(rooms.prefix(2)) { room in
                    RoomBubble(room: room, unreadCount: room == rooms[0] ? 3 : 0) {}
                        .bubbleWobble(true, seed: room.id, reduceMotion: false)
                }
            }
            HStack(spacing: BubbleMetrics.spacing) {
                ForEach(rooms[2..<4]) { room in
                    RoomBubble(room: room, unreadCount: room == rooms[3] ? 12 : 0) {}
                        .bubbleWobble(true, seed: room.id, reduceMotion: false)
                }
            }
            RoomBubble(room: rooms[4]) {}
                .bubbleWobble(true, seed: rooms[4].id, reduceMotion: true)
        }
        .scaleEffect(0.6)
    }
}

#Preview("Wobbling") { BubbleWobbleGallery() }
#Preview("Dark, large text", traits: .darkLargeText()) { BubbleWobbleGallery() }
#endif
#endif
