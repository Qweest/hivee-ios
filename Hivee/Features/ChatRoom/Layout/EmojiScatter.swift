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
    static let minimumSize: CGFloat = 26
    static let maximumSize: CGFloat = 78
    static let maximumRotationDegrees = 28.0
    /// Average area per emoji; lower is denser.
    static let areaPerStamp: CGFloat = 116 * 116
    /// Fraction of the two radii that neighbors must keep apart; below 1 allows slight overlap.
    static let spacingFactor: CGFloat = 0.85
    static let attemptsPerStamp = 30

    static func seed(for id: UUID) -> UInt64 {
        id.uuidString.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
    }

    static func stamps(in size: CGSize, seed: UInt64) -> [EmojiStamp] {
        guard size.width > 0, size.height > 0 else { return [] }
        // Centers may sit just past the edges so the pattern continues under them.
        let bleed = maximumSize / 2
        let area = CGRect(x: -bleed, y: -bleed, width: size.width + bleed * 2, height: size.height + bleed * 2)
        let target = max(1, Int(area.width * area.height / areaPerStamp))
        var stamps: [EmojiStamp] = []
        // Rejection sampling avoids visible rows and columns; the attempt cap bounds the work.
        for attempt in 0..<(target * attemptsPerStamp) {
            guard stamps.count < target else { break }
            let cell = UInt64(attempt)
            // Squaring biases toward small emojis, so large ones stand out.
            let sizeFraction = CGFloat(random(seed, cell, 2))
            let stampSize = minimumSize + (maximumSize - minimumSize) * sizeFraction * sizeFraction
            let center = CGPoint(x: area.minX + CGFloat(random(seed, cell, 0)) * area.width,
                                 y: area.minY + CGFloat(random(seed, cell, 1)) * area.height)
            guard stamps.allSatisfy({
                hypot($0.center.x - center.x, $0.center.y - center.y) >= ($0.size + stampSize) / 2 * spacingFactor
            }) else { continue }
            let rotation = (random(seed, cell, 3) - 0.5) * 2 * maximumRotationDegrees
            stamps.append(EmojiStamp(center: center, size: stampSize, rotationDegrees: rotation))
        }
        return stamps
    }

    /// SplitMix64 keyed by seed, attempt and channel, returning a value in 0..<1.
    private static func random(_ seed: UInt64, _ cell: UInt64, _ channel: UInt64) -> Double {
        var value = seed &+ cell &* 0x9E3779B97F4A7C15 &+ channel &* 0xD1B54A32D192ED03
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        value ^= value >> 31
        return Double(value >> 11) / Double(UInt64(1) << 53)
    }
}
