#if os(iOS)
import AVFoundation
import ImageIO
import SwiftUI
import UIKit

/// A photo or video inside its bubble, inset by a thin rim of the bubble's color, its corners following the
/// bubble's at the same distance; the tail is the bubble's own. Its size comes from the photo's
/// proportions from the first frame, so nothing moves as it loads: until the photo
/// is on this device the blurred preview from the message shows, and the photo (a video's first
/// frame) fades in over it. One that is not on this device yet has the media status control in the
/// middle: a download button when it is large, or the spinner while it downloads; a video on this
/// device has a play symbol there.
struct MediaContent: View {
    let file: FileAttachment
    let media: FileAttachment.Media
    var download: () -> Void = {}
    @State private var image: UIImage?
    @State private var preview: UIImage?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Metrics {
        /// The widest a photo's bubble gets, about two-thirds of a phone's width.
        static let maxWidth: CGFloat = 260
        static let maxHeight: CGFloat = 320
        /// The rim of bubble color around the photo, so it still reads as a message.
        static let inset: CGFloat = 2
        /// The bubble's corner radius less the rim, so the rim is even all the way round.
        static let cornerRadius: CGFloat = MessageBubble.cornerRadius - inset
        /// Proportions beyond these (panoramas, long screenshots) are cropped to them.
        static let aspectRange: ClosedRange<Double> = 0.5...3
        static let previewBlur: CGFloat = 12
        /// How far a video's length sits from the photo's top-leading corner, clear of its curve.
        static let badgeInset: CGFloat = 8
    }

    init(file: FileAttachment, media: FileAttachment.Media, download: @escaping () -> Void = {}) {
        self.file = file
        self.media = media
        self.download = download
        // A photo already loaded shows at once, so a row recreated while scrolling never blinks.
        _image = State(initialValue: file.canOpen ? PhotoCache.shared.image(for: file) : nil)
        _preview = State(initialValue: UIImage(data: media.preview))
    }

    private var aspectRatio: Double { min(max(media.aspectRatio, Metrics.aspectRange.lowerBound), Metrics.aspectRange.upperBound) }

    var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .frame(maxWidth: Metrics.maxWidth - 2 * Metrics.inset, maxHeight: Metrics.maxHeight - 2 * Metrics.inset)
            .background {
                ZStack {
                    if let preview {
                        Image(uiImage: preview)
                            .resizable()
                            .scaledToFill()
                            .blur(radius: Metrics.previewBlur, opaque: true)
                    }
                    // Only while it is on this device: a copy that is gone leaves the blurred preview.
                    if let image, file.canOpen {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity)
                    }
                }
                .animation(Motion.gentle(reduceMotion: reduceMotion), value: image != nil)
            }
            .clipShape(.rect(cornerRadius: Metrics.cornerRadius, style: .continuous))
            .overlay {
                if let status {
                    MediaStatusButton(status: status, download: download)
                }
            }
            .overlay(alignment: .topLeading) {
                MessagePills(pills)
                    .padding(Metrics.badgeInset)
            }
            .padding(Metrics.inset)
            .task(id: file.canOpen ? file.url : nil) { await loadImage() }
    }

    /// A video's length, then the size of anything waiting for a tap to download.
    private var pills: [MessagePills.Pill] {
        var pills: [MessagePills.Pill] = []
        if let duration = media.duration, media.kind == .video {
            pills.append(.init(id: "length", text: MessagePills.length(duration)))
        }
        if file.state == .offered {
            pills.append(.init(id: "size", text: FileRow.sizeText(file.size)))
        }
        if file.state == .unavailable {
            pills.append(.init(id: "unavailable", text: "Unavailable", isWarning: true))
        }
        return pills
    }

    private var status: MediaStatusButton.Status? {
        switch file.state {
        case .offered: .download(size: file.size)
        case .downloading: .loading
        case .ready: media.kind == .video ? .play : nil
        case .unavailable: nil
        }
    }

    /// Loads the photo off the main thread, at the size it is shown, once it is on this device.
    private func loadImage() async {
        guard image == nil, file.canOpen else { return }
        let pixels = Int(max(Metrics.maxWidth, Metrics.maxHeight) * displayScale)
        image = await PhotoCache.shared.load(file, maxPixelSize: pixels, isVideo: media.kind == .video)
    }
}

/// Short labels side by side, over the top-leading corner of a picture or on a file's size line,
/// such as a video's length (“0:22”, “1:02:05”), the size of media waiting to be downloaded
/// (“24 MB”), or “Unavailable” for something that can't be on this device. Each is white on a
/// small translucent capsule, dark like a video's length in Photos or red for a warning: plain
/// rather than glass, so it reads the same over any picture or bubble. Any pill that comes or goes fades on the gentle curve, and
/// the ones after it slide into place; with Reduce Motion they only fade. They only show:
/// VoiceOver reads the same with the message, and taps pass through to the message.
struct MessagePills: View {
    /// One label; its id keeps it the same pill while its text changes.
    struct Pill: Identifiable, Equatable {
        let id: String
        let text: String
        /// Red, for something that went wrong, rather than dark.
        var isWarning = false
    }

    let pills: [Pill]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ pills: [Pill]) { self.pills = pills }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(pills) { pill in
                Text(pill.text)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(pill.isWarning ? Color.red.opacity(0.55) : .black.opacity(0.45), in: .capsule)
                    .transition(.opacity)
            }
        }
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: pills)
        // Past this it would cover too much of a small picture.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A video's length: minutes and seconds, with hours from an hour.
    static func length(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: seconds >= 3600 ? .hourMinuteSecond : .minuteSecond))
    }
}

/// Photos and videos' first frames decoded at the size they are shown, kept while memory allows, so scrolling back to one
/// shows it at once. Each is kept under its engine file id as well as its place: the engine reuses
/// a deleted file's name for a later file of the same name, which must not show the old picture.
/// A photo only on screen so far has no id, but its place is a folder of its own.
final class PhotoCache: @unchecked Sendable {
    static let shared = PhotoCache()
    private let images = NSCache<NSString, UIImage>()

    private static func key(_ file: FileAttachment) -> NSString? {
        file.url.map { "\(file.fileID.map(String.init) ?? "local")|\($0.path)" as NSString }
    }

    func image(for file: FileAttachment) -> UIImage? {
        Self.key(file).flatMap { images.object(forKey: $0) }
    }

    func load(_ file: FileAttachment, maxPixelSize: Int, isVideo: Bool = false) async -> UIImage? {
        guard let url = file.url, let key = Self.key(file) else { return nil }
        if let cached = images.object(forKey: key) { return cached }
        if isVideo, let frame = await Self.firstFrame(of: url, maxPixelSize: maxPixelSize) {
            images.setObject(frame, forKey: key)
            return frame
        }
        let loaded = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                  ] as CFDictionary) else { return nil }
            return UIImage(cgImage: image)
        }.value
        if let loaded { images.setObject(loaded, forKey: key) }
        return loaded
    }

    /// A video's first frame, upright; nil if it can't be read.
    private static func firstFrame(of url: URL, maxPixelSize: Int) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        return (try? await generator.image(at: .zero)).map { UIImage(cgImage: $0.image) }
    }
}
#endif
