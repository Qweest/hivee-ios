#if os(iOS)
import SwiftUI

/// A voice message in its bubble: its status button (play or pause, as files show theirs), the
/// recording's waveform and its length.
/// The bubble is wider for a longer message; at the largest text sizes the waveform gets narrower so
/// the bubble still fits. Tapping the bubble plays it, or pauses it while it plays; one message
/// plays at a time. The played part of the waveform is solid and the rest faint, and the length
/// counts down while it plays; once started, tapping the waveform plays from that point. Before the recording is
/// on this device, the button is a download arrow (or a spinner while it comes) and the waveform
/// rests as a row of short bars; its real shape fades in once the recording is here.
struct VoiceContent: View {
    let messageID: String
    let file: FileAttachment
    let voice: FileAttachment.Voice
    let isOutgoing: Bool
    @ScaledMetric(relativeTo: .body) private var waveHeight: CGFloat = 24
    /// The play button's size, which an unavailable message's glass button takes too.
    @ScaledMetric(relativeTo: .body) private var buttonSize: CGFloat = 32
    /// The waveform once read, with the recording it was read from, since the bubble's view can be
    /// reused for another message.
    @State private var loaded: (url: URL, levels: [Float])?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let spacing: CGFloat = 10
        /// The waveform's width for the shortest message and for one of a minute or longer, in
        /// proportion between, as long as the bubble has room.
        static let shortWave: CGFloat = 96
        static let longWave: CGFloat = 196
        /// The narrowest it gets when the button and length need the room.
        static let narrowestWave: CGFloat = 40
    }

    private var player: VoicePlayer { .shared }
    private var isCurrent: Bool { player.messageID == messageID }
    private var isPlaying: Bool { isCurrent && player.isPlaying }
    /// The recording, once it is on this device.
    private var url: URL? { file.canOpen ? file.url : nil }

    /// The waveform, once read; nil while it isn't, or when it can't be.
    private var levels: [Float]? {
        guard let url else { return nil }
        let levels = loaded?.url == url ? loaded?.levels : VoiceWaveforms.cached(url)
        return levels?.isEmpty == false ? levels : nil
    }

    /// How much of it has played, from 0 to 1.
    private var progress: Double {
        guard isCurrent, player.duration > 0 else { return 0 }
        return min(1, player.elapsed / player.duration)
    }

    private var waveWidth: CGFloat {
        Metrics.shortWave + (Metrics.longWave - Metrics.shortWave) * min(1, CGFloat(voice.duration) / 60)
    }

    /// The length, counting down while it plays from the length shown at rest, so it never goes
    /// up a second as it starts.
    private var lengthText: String {
        guard isCurrent, player.elapsed > 0 else { return MessagePills.length(voice.duration) }
        return MessagePills.length(max(0, voice.duration - Int(player.elapsed)))
    }

    var body: some View {
        HStack(spacing: Metrics.spacing) {
            if file.state == .unavailable {
                MediaStatusButton(status: .unavailable(noun: file.noun), diameter: buttonSize)
            } else {
                FileStatusIcon(symbol: file.state == .offered ? "arrow.down.circle.fill"
                                   : isPlaying ? "pause.circle.fill" : "play.circle.fill",
                               isLoading: file.state == .downloading, isOutgoing: isOutgoing)
            }
            waveform
            Text(lengthText)
                .font(.caption.monospacedDigit())
                .opacity(0.8)
                .fixedSize()
        }
        // Read when the bubble appears, so measuring rows never reads one.
        .task(id: url) {
            guard let url, VoiceWaveforms.cached(url) == nil else { return }
            loaded = (url: url, levels: await VoiceWaveforms.levels(for: url))
        }
    }

    private var waveform: some View {
        ZStack {
            if let levels {
                VoiceBars(levels: levels, progress: progress)
                    .transition(.opacity)
            } else {
                VoiceBars(levels: nil, progress: 0)
                    .transition(.opacity)
            }
        }
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: levels == nil)
        .frame(minWidth: Metrics.narrowestWave, idealWidth: waveWidth, maxWidth: waveWidth)
        .frame(height: waveHeight)
        .overlay {
            // Once it is playing or paused part way, tapping it plays from there; before that the
            // waveform is most of the bubble, so a tap plays from the start as the bubble's would.
            // Until the recording is here the tap goes to the bubble, which downloads it.
            GeometryReader { geometry in
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { point in
                        guard let url, geometry.size.width > 0 else { return }
                        if isCurrent {
                            player.seek(messageID, url: url, to: min(1, max(0, point.x / geometry.size.width)))
                        } else {
                            player.toggle(messageID, url: url)
                        }
                    }
            }
            .allowsHitTesting(url != nil)
        }
    }
}

/// A recording's waveform as bars across whatever width it gets: as many as fit, each as tall as
/// its stretch of the recording is loud, or short resting bars while that isn't known; the played
/// part solid and the rest faint. Drawn in one pass, so playing redraws it cheaply.
struct VoiceBars: View {
    let levels: [Float]?
    /// How much has played, from 0 to 1.
    let progress: Double

    private enum Metrics {
        static let barWidth: CGFloat = 3
        static let barSpacing: CGFloat = 2
        /// A resting bar's height, as a fraction of the most.
        static let restingBar: Float = 0.15
        static let unplayedOpacity: Double = 0.45
    }

    var body: some View {
        Canvas { context, size in
            let step = Metrics.barWidth + Metrics.barSpacing
            let count = Int((size.width + Metrics.barSpacing) / step)
            for (index, level) in Self.resample(levels, to: count).enumerated() {
                let height = max(Metrics.barWidth, CGFloat(level) * size.height)
                let bar = CGRect(x: CGFloat(index) * step, y: (size.height - height) / 2, width: Metrics.barWidth, height: height)
                var layer = context
                layer.opacity = Double(index) / Double(count) < progress ? 1 : Metrics.unplayedOpacity
                layer.fill(Capsule().path(in: bar), with: .foreground)
            }
        }
        .accessibilityHidden(true)
    }

    /// The waveform's levels spread over the given number of bars, or resting bars while unknown.
    /// Each bar covers an equal stretch of the levels and is as tall as the loudest in it, so a
    /// narrow waveform keeps its peaks rather than skipping them; with more bars than levels,
    /// neighbouring bars repeat a level.
    static func resample(_ levels: [Float]?, to count: Int) -> [Float] {
        guard count > 0 else { return [] }
        guard let levels, !levels.isEmpty else { return Array(repeating: Metrics.restingBar, count: count) }
        return (0..<count).map { index in
            let start = index * levels.count / count
            let end = max(start + 1, (index + 1) * levels.count / count)
            return levels[start..<end].max() ?? 0
        }
    }
}

#if DEBUG
/// Sent and ready, waiting to download, downloading, unavailable, then the bars played part way.
struct VoiceMessageGallery: View {
    var body: some View {
        VStack(alignment: .trailing, spacing: 12) {
            MessageRow(message: .stored(itemID: 1, isOutgoing: true, text: "", date: .now,
                                           file: FileAttachment(fileID: 1, name: "voice.m4a", size: 48_000,
                                                                url: DemoMessages.voiceFile(seconds: 12), state: .ready,
                                                                voice: .init(duration: 12))))
            MessageRow(message: .stored(itemID: 2, isOutgoing: false, text: "", date: .now,
                                           file: FileAttachment(fileID: 2, name: "voice.m4a", size: 900_000, state: .offered,
                                                                voice: .init(duration: 95))))
            MessageRow(message: .stored(itemID: 3, isOutgoing: false, text: "", date: .now,
                                           file: FileAttachment(fileID: 3, name: "voice.m4a", size: 90_000, state: .downloading,
                                                                voice: .init(duration: 4))))
            MessageRow(message: .stored(itemID: 4, isOutgoing: false, text: "", date: .now,
                                           file: FileAttachment(fileID: 4, name: "voice.m4a", size: 90_000, state: .unavailable,
                                                                voice: .init(duration: 30))),
                          status: nil)
            VoiceBars(levels: (0..<48).map { Float(0.3 + 0.7 * abs(sin(Double($0) / 3))) }, progress: 0.4)
                .frame(width: 196, height: 24)
                .foregroundStyle(.white)
                .padding()
                .background(Color.accentColor, in: .capsule)
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .background(PreviewRoomColor())
    }
}

#Preview("Voice messages") { VoiceMessageGallery() }
#Preview("Dark, large text", traits: .darkLargeText(.accessibility5)) { VoiceMessageGallery() }
#endif

#endif
