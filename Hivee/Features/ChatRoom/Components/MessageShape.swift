#if os(iOS)
import SwiftUI

/// A message's outline: a rounded rectangle, drawn larger than its frame while it is still the
/// size of the control it was sent from, optionally with a tail. One shape covers every kind of
/// message: with a tail for a text bubble ending a run, without one for a picture, and with a
/// corner radius of half its size for a circle. It can also cover just part of its frame, such as a
/// file's icon above its name.
///
/// The tail is a small hook at one bottom corner that flares out past the side, its tip level with
/// the bottom, and curls back into the corner's own rounding. It is drawn over the plain rounded
/// shape, so the other corners are exactly those of an outline without one. It stays within the
/// outline's height and only reaches into the margin beside it.
struct MessageShape: Shape {
    enum Tail { case none, leading, trailing }

    var grow: CGSize
    var cornerRadius: CGFloat
    var tail: Tail = .none
    /// The outline's size at the top middle of the frame, for a message whose outline is only part
    /// of it (a file's icon above its name); nil to cover the whole frame.
    var size: CGSize? = nil

    private enum Metrics {
        /// How far the tip reaches past the outline's side.
        static let reach: CGFloat = 5
        /// How far up the side and in along the bottom the tail replaces the rounded corner,
        /// starting and ending on the straight edges so it joins them smoothly.
        static let span: CGFloat = 28
        /// How high the underside curls up between the tip and the bottom edge.
        static let curl: CGFloat = 3.5
    }

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(grow.width, grow.height), cornerRadius) }
        set {
            grow = CGSize(width: newValue.first.first, height: newValue.first.second)
            cornerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let base = size.map { CGRect(x: rect.midX - $0.width / 2, y: rect.minY, width: $0.width, height: $0.height) } ?? rect
        let body = CGRect(x: base.minX, y: base.minY, width: base.width + grow.width, height: base.height + grow.height)
        let path = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: body)
        guard tail != .none else { return path }
        // Drawn at the bottom-trailing corner; mirrored for the leading one. It covers the whole
        // corner, so its own outline replaces the corner's rounding there.
        let side = body.maxX, bottom = body.maxY
        // A one-line message is barely taller than its two corners: the tail then starts halfway up,
        // below the top corner's rounding.
        let rise = min(Metrics.span, body.height / 2), run = min(Metrics.span, body.width / 2)
        var hook = Path()
        hook.move(to: CGPoint(x: side, y: bottom - rise))
        // Straight down the side, flaring out to the tip.
        hook.addCurve(to: CGPoint(x: side + Metrics.reach, y: bottom),
                      control1: CGPoint(x: side, y: bottom - rise * 0.45),
                      control2: CGPoint(x: side + 1, y: bottom - 2))
        // Back under: curling up a little, then settling onto the bottom edge.
        hook.addCurve(to: CGPoint(x: side - run, y: bottom),
                      control1: CGPoint(x: side - 2, y: bottom - Metrics.curl),
                      control2: CGPoint(x: side - run * 0.5, y: bottom))
        // Closed inside the body, which covers the rest.
        hook.addLine(to: CGPoint(x: side - run, y: bottom - rise))
        hook.closeSubpath()
        if tail == .leading {
            hook = hook.applying(CGAffineTransform(translationX: body.midX, y: 0).scaledBy(x: -1, y: 1)
                .translatedBy(x: -body.midX, y: 0))
        }
        // A true union: mirroring reverses the hook's direction, and simply adding it would then
        // cut it out of the body where they overlap.
        return path.union(hook)
    }
}

#if DEBUG
/// The outlines every kind of message uses: a bubble ending a run on either side, one without a
/// tail, a rounded picture, a file's icon at the top of its frame (outlined), and a circle.
private struct MessageShapePreview: View {
    var body: some View {
        VStack(spacing: 16) {
            MessageShape(grow: .zero, cornerRadius: 18, tail: .trailing).fill(Color.accentColor).frame(width: 200, height: 44)
            MessageShape(grow: .zero, cornerRadius: 18, tail: .leading).fill(Color(uiColor: .tertiarySystemBackground)).frame(width: 200, height: 44)
            MessageShape(grow: .zero, cornerRadius: 18).fill(Color.accentColor).frame(width: 200, height: 44)
            MessageShape(grow: .zero, cornerRadius: 20).fill(.orange).frame(width: 160, height: 120)
            MessageShape(grow: .zero, cornerRadius: 14, size: CGSize(width: 96, height: 96))
                .fill(.orange).frame(width: 140, height: 140).border(.secondary)
            MessageShape(grow: .zero, cornerRadius: 32).fill(Color.accentColor).frame(width: 64, height: 64)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PreviewRoomColor())
    }
}

#Preview("Outlines") { MessageShapePreview() }
#Preview("Outlines, dark, large text", traits: .darkLargeText()) { MessageShapePreview() }
#endif
#endif
