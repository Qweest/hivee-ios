#if os(iOS)
import SwiftUI

/// A small mark on a bubble's rim, like an app icon's badge: white content on a colored capsule,
/// ringed with the background color so it stands clear of the bubble. A single symbol or digit
/// makes a circle at every text size; longer content stretches it into a capsule. The unread count and the delete button while
/// editing are both one.
struct RimBadge<Content: View>: View {
    let fill: Color
    @ViewBuilder let content: Content

    var body: some View {
        RimBadgeLayout {
            content
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
        }
        .background(fill, in: .capsule)
            .padding(RimBadgeMetrics.ring)
            .background(Color(uiColor: .systemBackground), in: .capsule)
            // The bubble keeps its size at every text size; the badge grows only so far with it.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// Sizes the badge around its content: at least `minSize` tall, never narrower than tall, and
/// wider only when the content and its side padding need it. A fixed minimum width made one wide
/// glyph, or a digit at a large text size, stretch the circle into a capsule.
private struct RimBadgeLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let content = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        let height = max(RimBadgeMetrics.minSize, content.height)
        return CGSize(width: max(height, content.width + 2 * RimBadgeMetrics.horizontalPadding), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
    }
}

private enum RimBadgeMetrics {
    static let minSize: CGFloat = 28
    static let horizontalPadding: CGFloat = 7
    static let ring: CGFloat = 3
}

#if DEBUG
private struct RimBadgeGallery: View {
    var body: some View {
        HStack(spacing: 16) {
            RimBadge(fill: Color(uiColor: .systemRed)) { Text("3") }
            RimBadge(fill: Color(uiColor: .systemRed)) { Text("99+") }
            RimBadge(fill: Color(uiColor: .systemGray)) { Image(systemName: "xmark").fontWeight(.bold).imageScale(.small) }
        }
        .padding()
        .background(Color.teal)
    }
}

#Preview("Badges") { RimBadgeGallery() }
#Preview("Dark") { RimBadgeGallery().preferredColorScheme(.dark) }
#Preview("Large type") { RimBadgeGallery().environment(\.dynamicTypeSize, .accessibility3) }
#endif
#endif
