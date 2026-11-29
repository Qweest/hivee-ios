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
    func roundGlass() -> some View {
        glassEffect(.regular, in: .circle)
    }
}

#endif
