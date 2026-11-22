#if os(iOS)
import SwiftUI

/// The round glass control in the middle of a photo or video: one glass circle that stays in place
/// while its contents change. Waiting to be downloaded, it holds a download arrow, and tapping it
/// downloads it (VoiceOver also reads its size); while it downloads, the arrow fades into a
/// spinner and the circle no longer responds. A video on this device shows a play symbol, which
/// leaves taps to the message, so tapping anywhere on it opens it.
struct MediaStatusButton: View {
    enum Status: Equatable {
        case download(size: Int64)
        case loading
        case play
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
                case .play:
                    Image(systemName: "play.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        // The triangle's weight sits left of its frame's center.
                        .offset(x: 2)
                        .transition(.opacity)
                }
            }
            .frame(width: Self.diameter, height: Self.diameter)
            .contentShape(Circle())
            .animation(Motion.gentle(reduceMotion: reduceMotion), value: status)
        }
        .buttonStyle(.plain)
        // Not disabled, which would dim the spinner and the play symbol; it simply stops taking taps.
        .allowsHitTesting(isDownload)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(status == .loading ? "Downloading" : status == .play ? "Play" : "Download")
        .accessibilityValue(sizeText)
    }

    private var isDownload: Bool {
        if case .download = status { true } else { false }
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
#Preview("Play") {
    MediaStatusButton(status: .play)
        .frame(width: 240, height: 180)
        .background(LinearGradient(colors: [.orange, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(.rect(cornerRadius: 18))
}
#Preview("Dark") { MediaStatusButtonPreview().preferredColorScheme(.dark) }
#Preview("Large text") { MediaStatusButtonPreview().environment(\.dynamicTypeSize, .accessibility3) }
#endif
#endif
