import Foundation
import CoreGraphics

/// One decorative emoji in a room background.
struct EmojiStamp: Equatable {
    let center: CGPoint
    let size: CGFloat
    let rotationDegrees: Double
}

/// Stable, room-specific random scatter. The same room and canvas size always produce the same
/// stamps, so the background does not jump between redraws.
enum EmojiScatter {
    /// The few sizes an emoji can have, with how often each appears: mostly small, some medium,
    /// a few large, so the field has a calm rhythm instead of every size at once.
    static let sizeTiers: [(size: CGFloat, weight: Double)] = [(40, 0.5), (56, 0.32), (84, 0.18)]
    static var minimumSize: CGFloat { sizeTiers.map(\.size).min()! }
    static var maximumSize: CGFloat { sizeTiers.map(\.size).max()! }
    static let maximumRotationDegrees = 40.0
    /// Average area per emoji; lower is denser.
    static let areaPerStamp: CGFloat = 140 * 140
    /// Places tried for each emoji; the one farthest from its neighbors wins.
    static let candidatesPerStamp = 40

    static func seed(for id: UUID) -> UInt64 {
        id.uuidString.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
    }

    static func stamps(in size: CGSize, seed: UInt64) -> [EmojiStamp] {
        guard size.width > 0, size.height > 0 else { return [] }
        // Centers may sit just past the edges so the pattern continues under them.
        let bleed = maximumSize / 2
        let area = CGRect(x: -bleed, y: -bleed, width: size.width + bleed * 2, height: size.height + bleed * 2)
        let count = max(1, Int(area.width * area.height / areaPerStamp))
        // Larger emojis are placed first, while there is the most room, and smaller ones fill in.
        let sizes = (0..<count).map { tierSize(random(seed, UInt64($0), 2)) }.sorted(by: >)
        var stamps: [EmojiStamp] = []
        for (index, stampSize) in sizes.enumerated() {
            let stamp = UInt64(index)
            // Best candidate: of several random places, keep the one with the widest gap to its
            // nearest neighbor (edge to edge). This spreads emojis evenly without lining them up.
            var best = CGPoint.zero
            var bestGap = -CGFloat.infinity
            for candidate in 0..<UInt64(candidatesPerStamp) {
                let channel = 4 + candidate * 2
                let center = CGPoint(x: area.minX + CGFloat(random(seed, stamp, channel)) * area.width,
                                     y: area.minY + CGFloat(random(seed, stamp, channel + 1)) * area.height)
                let gap = stamps.map {
                    hypot($0.center.x - center.x, $0.center.y - center.y) - ($0.size + stampSize) / 2
                }.min() ?? .infinity
                if gap > bestGap { best = center; bestGap = gap }
            }
            let rotation = (random(seed, stamp, 3) - 0.5) * 2 * maximumRotationDegrees
            stamps.append(EmojiStamp(center: best, size: stampSize, rotationDegrees: rotation))
        }
        return stamps
    }

    private static func tierSize(_ value: Double) -> CGFloat {
        var remaining = value
        for tier in sizeTiers {
            if remaining < tier.weight { return tier.size }
            remaining -= tier.weight
        }
        return sizeTiers.last!.size
    }

    /// SplitMix64 keyed by seed, stamp and channel, returning a value in 0..<1.
    private static func random(_ seed: UInt64, _ cell: UInt64, _ channel: UInt64) -> Double {
        var value = seed &+ cell &* 0x9E3779B97F4A7C15 &+ channel &* 0xD1B54A32D192ED03
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        value ^= value >> 31
        return Double(value >> 11) / Double(UInt64(1) << 53)
    }
}
