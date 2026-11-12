#if os(iOS)
import SwiftUI

/// Tuning shared by every `GlassLoadingCard`.
enum GlassLoadingCardStyle {
    /// The content's spring in; reuse it to stage anything that appears with the content.
    static let appearance = Animation.spring(response: 0.5, dampingFraction: 0.72)
    static let reducedMotion = Animation.easeOut(duration: 0.2)
    fileprivate static let cornerRadius: CGFloat = 36
    fileprivate static let spinnerPadding: CGFloat = 28
    /// Content with its own rounded shape stays concentric when its radius is
    /// `cornerRadius - contentPadding`.
    static let contentPadding: CGFloat = 10
    fileprivate static let contentStartScale: CGFloat = 0.4
}

/// A glass surface that shows a system spinner while loading and its content once ready. The
/// spinner fades out, the content grows in with a spring, and the glass resizes between them.
/// Failure is the caller's job: the card has no error state.
struct GlassLoadingCard<Content: View>: View {
    let isLoading: Bool
    let loadingLabel: LocalizedStringKey
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if isLoading {
                ProgressView()
                    .controlSize(.large)
                    .padding(GlassLoadingCardStyle.spinnerPadding)
                    .accessibilityLabel(Text(loadingLabel))
                    .transition(.opacity)
            } else {
                content()
                    .padding(GlassLoadingCardStyle.contentPadding)
                    .transition(reduceMotion ? .opacity
                                : .scale(scale: GlassLoadingCardStyle.contentStartScale).combined(with: .opacity))
            }
        }
        .glassSurface(cornerRadius: GlassLoadingCardStyle.cornerRadius)
        .animation(reduceMotion ? GlassLoadingCardStyle.reducedMotion : GlassLoadingCardStyle.appearance,
                   value: isLoading)
    }
}

private extension View {
    @ViewBuilder
    func glassSurface(cornerRadius: CGFloat) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.regularMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

#if DEBUG
private struct GlassLoadingCardPreview: View {
    @State var isLoading: Bool

    var body: some View {
        VStack(spacing: 32) {
            GlassLoadingCard(isLoading: isLoading, loadingLabel: "Loading") {
                RoundedRectangle(cornerRadius: 16).fill(.white).frame(width: 220, height: 220)
            }
            Button(isLoading ? "Finish loading" : "Start loading") { isLoading.toggle() }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LinearGradient(colors: [.purple, .orange], startPoint: .top, endPoint: .bottom))
    }
}

#Preview("Loading (tap to finish)") { GlassLoadingCardPreview(isLoading: true) }
#Preview("Loaded") { GlassLoadingCardPreview(isLoading: false) }
#Preview("Dark") { GlassLoadingCardPreview(isLoading: true).preferredColorScheme(.dark) }
#Preview("Large text") {
    GlassLoadingCardPreview(isLoading: true).environment(\.dynamicTypeSize, .accessibility3)
}
#endif

#endif
