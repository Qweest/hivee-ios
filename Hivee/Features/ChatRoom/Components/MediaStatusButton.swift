#if os(iOS)
import SwiftUI

/// The round glass control in the middle of a photo, a video or a file's icon: one glass circle that stays in place
/// while its contents change. Waiting to be downloaded, it holds a download arrow, and tapping it
/// downloads it (VoiceOver also reads its size); while it downloads, the arrow fades into a
/// spinner and the circle no longer responds. A video on this device shows a play symbol, which
/// leaves taps to the message, so tapping anywhere on it opens it. Something that can't be on this
/// device shows a crossed-out cloud, and tapping the circle (only the circle) says so in an alert.
struct MediaStatusButton: View {
    enum Status: Equatable {
        case download(size: Int64)
        case loading
        case play
        /// Can't be on this device; the noun names what, such as “photo”.
        case unavailable(noun: String)
    }

    let status: Status
    var download: () -> Void = {}
    /// 52 over a photo or video; smaller over a file's icon, so the icon still shows around it.
    static let standardDiameter: CGFloat = 52
    var diameter: CGFloat = standardDiameter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExplaining = false
    @Environment(\.isInFoldedStack) private var isInFoldedStack

    /// The symbols stay in proportion to the circle. The circle doesn't grow with the user's text
    /// size, so neither does its symbol, which would otherwise outgrow it.
    private var symbolFont: Font { .system(size: diameter * 0.4, weight: .semibold) }

    var body: some View {
        Button(action: tap) {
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
                        // Like the symbol, the spinner keeps one size in the circle.
                        .dynamicTypeSize(.large)
                        .transition(.opacity)
                case .play:
                    Image(systemName: "play.fill")
                        .font(symbolFont)
                        .foregroundStyle(.primary)
                        // The triangle's weight sits left of its frame's center.
                        .offset(x: 2)
                        .transition(.opacity)
                case .unavailable:
                    Image(systemName: "icloud.slash")
                        .font(symbolFont)
                        .foregroundStyle(.primary)
                        .transition(.opacity)
                }
            }
            .frame(width: diameter, height: diameter)
            .contentShape(Circle())
            .animation(Motion.gentle(reduceMotion: reduceMotion), value: status)
        }
        .buttonStyle(.plain)
        // Not disabled, which would dim the spinner and the play symbol; it simply stops taking taps.
        .allowsHitTesting(takesTaps)
        // Interactive glass lights up for touches around it too, not only on the button: a
        // long-press on a folded stack lit every card's button at once. So it reacts only while
        // the button itself can be tapped.
        .glassEffect(takesTaps && !isInFoldedStack ? .regular.interactive() : .regular, in: .circle)
        .unavailableAlert(isPresented: $isExplaining, noun: unavailableNoun ?? "file")
        .accessibilityLabel(spokenLabel)
        .accessibilityValue(sizeText)
    }

    private func tap() {
        if unavailableNoun != nil { isExplaining = true } else { download() }
    }

    private var spokenLabel: String {
        switch status {
        case .download: "Download"
        case .loading: "Downloading"
        case .play: "Play"
        case .unavailable: "Unavailable"
        }
    }

    private var unavailableNoun: String? {
        if case .unavailable(let noun) = status { noun } else { nil }
    }

    private var takesTaps: Bool { isDownload || unavailableNoun != nil }

    private var isDownload: Bool {
        if case .download = status { true } else { false }
    }

    private var sizeText: String {
        if case .download(let size) = status { FileContent.sizeText(size) } else { "" }
    }
}

extension EnvironmentValues {
    /// Inside a card of a folded stack, where a press spreads the stack rather than reaching the
    /// card's own controls.
    @Entry var isInFoldedStack = false
}

extension View {
    /// The alert saying something can't be on this device, such as “Photo Unavailable”.
    func unavailableAlert(isPresented: Binding<Bool>, noun: String) -> some View {
        alert("\(noun.capitalized(with: nil)) Unavailable", isPresented: isPresented) {
            Button("OK") {}
        } message: {
            Text("This \(noun) is no longer available.")
        }
    }
}

#endif
