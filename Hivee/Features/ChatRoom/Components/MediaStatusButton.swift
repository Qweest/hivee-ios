#if os(iOS)
import SwiftUI

/// The round glass control in the middle of a photo that is not on this device yet: one glass
/// circle that stays in place while its contents change. Waiting to be downloaded, it holds a
/// download arrow, and tapping it downloads the photo (VoiceOver also reads its size); while the
/// photo downloads, the arrow fades into a spinner and the circle no longer responds.
struct MediaStatusButton: View {
    enum Status: Equatable {
        case download(size: Int64)
        case loading
    }

    let status: Status
    var download: () -> Void = {}
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let diameter: CGFloat = 52

    var body: some View {
        Button(action: download) {
            ZStack {
                switch status {
                case .download:
                    Image(systemName: "arrow.down")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .transition(.opacity)
                case .loading:
                    // The arrow's color, rather than the system spinner's gray.
                    ProgressView()
                        .tint(.primary)
                        .transition(.opacity)
                }
            }
            .frame(width: Self.diameter, height: Self.diameter)
            .contentShape(Circle())
            .animation(Motion.gentle(reduceMotion: reduceMotion), value: status)
        }
        .buttonStyle(.plain)
        // Not disabled, which would dim the spinner; it simply stops taking taps.
        .allowsHitTesting(status != .loading)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(status == .loading ? "Downloading" : "Download")
        .accessibilityValue(sizeText)
    }

    private var sizeText: String {
        if case .download(let size) = status { FileRow.sizeText(size) } else { "" }
    }
}

#if DEBUG
private struct MediaStatusButtonPreview: View {
    @State private var status = MediaStatusButton.Status.download(size: 2_400_000)

    var body: some View {
        MediaStatusButton(status: status) { status = .loading }
            .frame(width: 240, height: 180)
            .background(LinearGradient(colors: [.orange, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
            .clipShape(.rect(cornerRadius: 18))
    }
}

#Preview("Media status") { MediaStatusButtonPreview() }
#Preview("Dark") { MediaStatusButtonPreview().preferredColorScheme(.dark) }
#Preview("Large text") { MediaStatusButtonPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif
#endif
