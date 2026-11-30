#if os(iOS)
import SwiftUI

/// The round glass control in the middle of a photo, a video or a file's icon: one glass circle that stays in place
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
    /// 52 over a photo or video; smaller over a file's icon, so the icon still shows around it.
    var diameter: CGFloat = 52
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The symbols stay in proportion to the circle. The small circle doesn't grow with the user's
    /// text size, so neither does its symbol, which would otherwise outgrow it.
    private var symbolFont: Font {
        diameter < 52 ? .system(size: diameter * 0.42, weight: .semibold) : .title3.weight(.semibold)
    }

    var body: some View {
        Button(action: download) {
            ZStack {
                switch status {
                case .download:
                    Image(systemName: "arrow.down")
                        .font(symbolFont)
                        .foregroundStyle(.primary)
                        .transition(.opacity)
                case .loading:
                    // The arrow's color, rather than the system spinner's gray.
                    ProgressView()
                        .tint(.primary)
                        // Like the symbol, the small circle's spinner keeps one size.
                        .dynamicTypeSize(diameter < 52 ? .large : dynamicTypeSize)
                        .transition(.opacity)
                case .play:
                    Image(systemName: "play.fill")
                        .font(symbolFont)
                        .foregroundStyle(.primary)
                        // The triangle's weight sits left of its frame's center.
                        .offset(x: 2)
                        .transition(.opacity)
                }
            }
            .frame(width: diameter, height: diameter)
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
        if case .download(let size) = status { FileContent.sizeText(size) } else { "" }
    }
}

#endif
