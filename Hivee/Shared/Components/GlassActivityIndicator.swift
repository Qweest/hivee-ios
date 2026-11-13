#if os(iOS)
import SwiftUI

/// A system spinner in a round glass bubble, for anything that is loading.
struct GlassActivityIndicator: View {
    /// What VoiceOver announces, such as “Creating invite link”.
    let label: LocalizedStringKey

    private static let diameter: CGFloat = 88

    var body: some View {
        ProgressView()
            .controlSize(.large)
            .frame(width: Self.diameter, height: Self.diameter)
            .roundGlass()
            .accessibilityLabel(Text(label))
    }
}

private extension View {
    @ViewBuilder
    func roundGlass() -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: .circle)
        } else {
            background(.regularMaterial, in: Circle())
        }
    }
}

#if DEBUG
private struct GlassActivityIndicatorPreview: View {
    var body: some View {
        GlassActivityIndicator(label: "Loading")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LinearGradient(colors: [.purple, .orange], startPoint: .top, endPoint: .bottom))
    }
}

#Preview("Light") { GlassActivityIndicatorPreview() }
#Preview("Dark") { GlassActivityIndicatorPreview().preferredColorScheme(.dark) }
#endif

#endif
