#if os(iOS)
import SwiftUI

/// A message's outline: a rounded rectangle, drawn larger than its frame while it is still the
/// size of the control it was sent from. One shape covers every kind of message: a text bubble, a
/// rounded picture, and, with a corner radius of half its size, a circle. It can also cover just
/// part of its frame, such as a file's icon above its name.
struct MessageShape: Shape {
    var grow: CGSize
    var cornerRadius: CGFloat
    /// The outline's size at the top middle of the frame, for a message whose outline is only part
    /// of it (a file's icon above its name); nil to cover the whole frame.
    var size: CGSize? = nil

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
        return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: body)
    }
}

#if DEBUG
/// The outlines every kind of message uses: a bubble, a rounded picture, a file's icon at the top
/// of its frame (outlined), and a circle.
private struct MessageShapePreview: View {
    var body: some View {
        VStack(spacing: 16) {
            MessageShape(grow: .zero, cornerRadius: 18).fill(Color(uiColor: .tertiarySystemBackground)).frame(width: 200, height: 44)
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
