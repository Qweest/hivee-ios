import SwiftUI

/// How a sent message travels from the control it was sent from into its place: it slides
/// sideways first and then rises, each starting gently, as in Messages.
enum SendMotion {
    /// Sideways, and the outline easing to the bubble's size: no overshoot, so it never passes
    /// the screen edge and the text never sits outside its shape.
    static let across = Animation(SoftStartSpring(spring: Spring(duration: 0.4, bounce: 0), ramp: 0.05))
    /// Upward, with a slight spring. Its longer soft start lets the sideways slide lead.
    static let up = Animation(SoftStartSpring(spring: Spring(duration: 0.5, bounce: 0.15), ramp: 0.25))
}

/// A spring that starts from rest: for the first `ramp` seconds its clock runs from still up to
/// normal speed, so the move eases in instead of leaving at full speed. It ends `ramp / 2`
/// later than the spring would on its own.
struct SoftStartSpring: CustomAnimation {
    let spring: Spring
    let ramp: TimeInterval

    func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
        let time = warped(time)
        guard time < spring.settlingDuration else { return nil }
        return spring.value(target: value, time: time)
    }

    func velocity<V: VectorArithmetic>(value: V, time: TimeInterval, context: AnimationContext<V>) -> V? {
        var velocity = spring.velocity(target: value, time: warped(time))
        velocity.scale(by: time < ramp ? time / ramp : 1)
        return velocity
    }

    /// Time as the spring sees it: speeds up evenly from zero to one over the ramp, then runs normally.
    private func warped(_ time: TimeInterval) -> TimeInterval {
        time < ramp ? time * time / (2 * ramp) : time - ramp / 2
    }
}

/// Moves a view up or down, animated on its own: unlike `offset`, it never merges with an
/// offset next to it, so the two can run on different timings.
struct VerticalShift: GeometryEffect {
    var y: CGFloat

    var animatableData: CGFloat {
        get { y }
        set { y = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 0, y: y))
    }
}
