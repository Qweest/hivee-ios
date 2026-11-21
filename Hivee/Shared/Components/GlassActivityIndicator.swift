#if os(iOS)
import SwiftUI

/// A system spinner in a round glass bubble, for anything that is loading: large in the middle of
/// a screen, or compact over a photo that is downloading.
struct GlassActivityIndicator: View {
    enum Size {
        case large, compact

        var diameter: CGFloat {
            switch self {
            case .large: 88
            case .compact: 52
            }
        }

        var controlSize: ControlSize {
            switch self {
            case .large: .large
            case .compact: .regular
            }
        }
    }

    /// What VoiceOver announces, such as “Creating invite link”.
    let label: LocalizedStringKey
    var size: Size = .large

    var body: some View {
        ProgressView()
            .controlSize(size.controlSize)
            .frame(width: size.diameter, height: size.diameter)
            .roundGlass()
            .accessibilityLabel(Text(label))
    }
}

private extension View {
    func roundGlass() -> some View {
        glassEffect(.regular, in: .circle)
    }
}

#if DEBUG
private struct GlassActivityIndicatorPreview: View {
    var body: some View {
        VStack(spacing: 40) {
            GlassActivityIndicator(label: "Loading")
            GlassActivityIndicator(label: "Loading", size: .compact)
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LinearGradient(colors: [.purple, .orange], startPoint: .top, endPoint: .bottom))
    }
}

#Preview("Light") { GlassActivityIndicatorPreview() }
#Preview("Dark") { GlassActivityIndicatorPreview().preferredColorScheme(.dark) }
#endif

#endif
