#if os(iOS)
import SwiftUI

/// The round button at the start of a file or voice message: the message's own symbol in a soft
/// circle of the bubble's text color (a document for a file; play or pause for a voice message),
/// a download arrow while it waits to be downloaded, and a spinner in its place while it
/// downloads. It changes itself: one symbol morphs into the next, and anything to or from the
/// spinner fades in while the old one goes at once. Photos and videos have their own glass button.
struct FileStatusIcon: View {
    /// A filled circle symbol, such as `document.circle.fill`.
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
            } else {
                Image(systemName: symbol)
                    .resizable()
                    .scaledToFit()
                    .symbolRenderingMode(.hierarchical)
                    .contentTransition(.symbolEffect(.replace))
                    .transition(Self.swap)
            }
        }
        .frame(width: size, height: size)
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: isLoading)
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: symbol)
        .accessibilityHidden(true)
    }
}

#if DEBUG
private struct FileStatusIconPreview: View {
    var body: some View {
        VStack(spacing: 16) {
            ForEach([false, true], id: \.self) { outgoing in
                HStack(spacing: 16) {
                    FileStatusIcon(symbol: "document.circle.fill", isLoading: false, isOutgoing: outgoing)
                    FileStatusIcon(symbol: "arrow.down.circle.fill", isLoading: false, isOutgoing: outgoing)
                    FileStatusIcon(symbol: "play.circle.fill", isLoading: false, isOutgoing: outgoing)
                    FileStatusIcon(symbol: "pause.circle.fill", isLoading: false, isOutgoing: outgoing)
                    FileStatusIcon(symbol: "play.circle.fill", isLoading: true, isOutgoing: outgoing)
                }
                .padding(12)
                .foregroundStyle(outgoing ? Color.white : Color.primary)
                .background(outgoing ? Color.accentColor : Color(uiColor: .tertiarySystemBackground), in: .capsule)
            }
        }
        .padding()
    }
}

#Preview("States") { FileStatusIconPreview() }
#Preview("Dark") { FileStatusIconPreview().preferredColorScheme(.dark) }
#Preview("Large text") { FileStatusIconPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
