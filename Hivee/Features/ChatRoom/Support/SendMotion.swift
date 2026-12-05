import SwiftUI

/// How a sent message travels from the control it was sent from into its place, along one curve:
/// it shrinks into its own shape while sliding sideways to its side, and bends upward as the
/// slide slows down.
enum SendMotion {
    private static let acrossSpring = SoftStartSpring(spring: Spring(duration: 0.3, bounce: 0.25), ramp: 0.05)
    /// Sideways, and a bubble from the field shrinking into its own shape: quick, with a little
    /// bounce that goes past its end by about 3% of the way.
    static let across = Animation(acrossSpring)
    /// The most a slide or shrink may go past its end: less than the screen margin (12) and the
    /// text's inset in its bubble (14), so a bubble never reaches the screen edge and its text
    /// never sticks out of it.
    static let maxOvershoot: CGFloat = 8

    /// `across` for a message that slides and shrinks by up to `travel` points: on a long way
    /// (a wide field, landscape, iPad) the bounce is lowered so it still goes no more than
    /// `maxOvershoot` past its end.
    static func across(travel: CGFloat) -> Animation {
        let bounce = acrossSpring.spring.bounce
        guard travel * overshoot(bounce: bounce) > maxOvershoot else { return across }
        // A spring's overshoot is e^(−πζ/√(1−ζ²)) for damping ratio ζ, and ζ = 1 − bounce.
        let lnFraction = log(Double(maxOvershoot / travel))
        let damping = -lnFraction / (Double.pi * Double.pi + lnFraction * lnFraction).squareRoot()
        return Animation(SoftStartSpring(spring: Spring(duration: acrossSpring.spring.duration, bounce: 1 - damping),
                                         ramp: acrossSpring.ramp))
    }

    /// How far past its end a spring with this bounce goes, as a fraction of the way.
    private static func overshoot(bounce: Double) -> CGFloat {
        let damping = 1 - bounce
        return bounce > 0 ? CGFloat(exp(-Double.pi * damping / (1 - damping * damping).squareRoot())) : 0
    }
    /// Upward, starting together with the slide, with a slight spring; things that grow (a file,
    /// a photo, big emoji) grow on it, so they don't swell over the composer before they leave.
    /// Its long soft start lets the upward speed build from zero while the quicker slide is under
    /// way, so the path bends instead of turning a corner.
    static let up = Animation(SoftStartSpring(spring: Spring(duration: 0.45, bounce: 0.15), ramp: 0.2))
    /// How long a just-sent row gets to settle in the list before it starts from the field.
    static let settleDelay: TimeInterval = 0.05
    /// When the list scrolls to a just-sent message: once the slide is 70% of the way across, as the
    /// rise gets going. Scrolling earlier carries the row, and the message with it, upward while
    /// it is still meant to slide sideways.
    static let scrollDelay = settleDelay + acrossSpring.time(toReach: 0.7)
    /// By when a sent message has landed and the list has scrolled to it: the soonest it may
    /// change size, as when it gains its link's preview card.
    static let landed: Duration = .milliseconds(800)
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

    /// How long it takes to cover `fraction` of the way.
    func time(toReach fraction: Double) -> TimeInterval {
        var time: TimeInterval = 0
        while time < spring.settlingDuration + ramp,
              spring.value(target: 1.0, time: warped(time)) < fraction { time += 0.001 }
        return time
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
