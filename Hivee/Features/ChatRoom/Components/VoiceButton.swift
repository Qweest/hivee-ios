#if os(iOS)
import SwiftUI

/// The round button at the start of a voice message: its own symbol in a soft circle of the
/// bubble's text color (play or pause; a crossed-out cloud when it can't be on this device),
/// a download arrow while it waits to be downloaded, and a spinner in its place while it
/// downloads. It changes itself: one symbol morphs into the next, and anything to or from the
/// spinner fades in while the old one goes at once. Photos, videos and files have their own glass
/// button.
struct VoiceButton: View {
    /// A filled circle symbol, such as `play.circle.fill`; any other symbol, such as `icloud.slash`,
    /// is drawn in the same soft circle.
    let symbol: String
    let isLoading: Bool
    let isOutgoing: Bool
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 32
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Appears by fading in; what it replaces is simply gone.
    private static let swap = AnyTransition.asymmetric(insertion: .opacity, removal: .identity)

    var body: some View {
        ZStack {
            if isLoading {
                ProgressView()
                    .tint(isOutgoing ? .white : nil)
                    .transition(Self.swap)
            } else if symbol.hasSuffix(".circle.fill") {
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .symbolRenderingMode(.hierarchical)
                    .contentTransition(.symbolEffect(.replace))
                    .transition(Self.swap)
            } else {
                // No circle version of this symbol: the same soft circle drawn under it, at the
                // shade hierarchical rendering gives the circle symbols' background.
                Image(systemName: symbol)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .frame(width: size, height: size)
                    .background(Circle().fill(.primary.opacity(0.25)))
                    .transition(Self.swap)
            }
        }
        .frame(width: size, height: size)
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: isLoading)
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: symbol)
        .accessibilityHidden(true)
    }
}

#endif
