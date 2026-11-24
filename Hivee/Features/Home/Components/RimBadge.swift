#if os(iOS)
import SwiftUI

/// A small circle on a bubble's rim, like an app icon's badge: white content centered on a colored
/// circle, ringed with the background color so it stands clear of the bubble. Content wider than
/// the circle stretches it into a capsule. The circle grows with the text size up to a limit. The
/// unread count and the delete button while editing are both one.
struct RimBadge<Content: View>: View {
    let fill: Color
    @ViewBuilder let content: Content
    @ScaledMetric(relativeTo: .subheadline) private var diameter: CGFloat = 28

    var body: some View {
        content
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 4)
            .frame(minWidth: diameter, minHeight: diameter)
            .background(fill, in: .capsule)
            .padding(3)
            .background(Color(uiColor: .systemBackground), in: .capsule)
            // The bubble keeps its size at every text size; the badge grows only so far with it.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

#if DEBUG
private struct RimBadgeGallery: View {
    var body: some View {
        HStack(spacing: 16) {
            RimBadge(fill: Color(uiColor: .systemRed)) { Text("3") }
            RimBadge(fill: Color(uiColor: .systemRed)) { Text("12") }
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
