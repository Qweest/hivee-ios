#if os(iOS)
import SwiftUI

/// Groups related glass into one system container.
struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        GlassEffectContainer(spacing: spacing, content: content)
    }
}
#endif
