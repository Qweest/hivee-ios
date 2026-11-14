import SwiftUI

/// Shared animation timing, so motion feels the same everywhere. New animations use these;
/// Home's honeycomb keeps its own tuned springs.
enum Motion {
    /// The standard spring for things that move, grow or slide in.
    static let spring = Animation.spring(springCurve)
    /// The same spring for keyframe animations.
    static let springCurve = Spring(duration: 0.4, bounce: 0.3)
    /// A spring without bounce, for fades and other subtle changes.
    static let gentle = Animation.spring(duration: 0.35, bounce: 0)
    /// What every animation becomes with Reduce Motion: a short fade without travel or bounce.
    static let reduced = Animation.easeOut(duration: 0.2)

    static func spring(reduceMotion: Bool) -> Animation { reduceMotion ? reduced : spring }
    static func gentle(reduceMotion: Bool) -> Animation { reduceMotion ? reduced : gentle }
}
