#if os(iOS)
import AVFoundation
import ImageIO
import SwiftUI
import UIKit

/// A photo or video as the message itself, with no bubble: the picture with a bubble's rounded
/// corners, lifted off the room by a soft shadow; a video tells itself apart by its length pill and
/// play button. Its size comes from the photo's
/// proportions from the first frame, so nothing moves as it loads: until the photo
/// is on this device the blurred preview from the message shows, and the photo (a video's first
/// frame) fades in over it. One that is not on this device yet has the media status control in the
/// middle: a download button when it is large, or the spinner while it downloads; a video on this
/// device has a play symbol there.
///
/// In a stack it is laid out at its card's size rather than shrunk, so its button and pills keep
/// their size; on a narrow card the button is the smaller one and the size pill sits in the bottom corner.
struct MediaContent: View {
    let file: FileAttachment
    let media: FileAttachment.Media
    /// The size to lay it out at, such as a stack's card; its own size when nil.
    var size: CGSize?
    var download: () -> Void = {}
    @State private var image: UIImage?
    @State private var preview: UIImage?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Metrics {
        /// The widest a photo or video gets, about two-thirds of a phone's width.
        static let maxWidth: CGFloat = 260
        static let maxHeight: CGFloat = 320
        /// Its corners, the same as a bubble's.
        static let cornerRadius: CGFloat = MessageLook.bubbleCornerRadius
        /// Proportions beyond these (panoramas, long screenshots) are cropped to them.
        static let aspectRange: ClosedRange<Double> = 0.5...3
        static let previewBlur: CGFloat = 12
        /// How far a video's length sits from the photo's top-leading corner, clear of its curve.
        static let badgeInset: CGFloat = 8
        /// A card narrower than this (a portrait one in a stack) gets the smaller button and its
        /// size pill in the bottom corner, so everything fits.
        static let narrowWidth: CGFloat = 100
        /// The button's size on such a card: still a full touch target.
        static let narrowButtonDiameter: CGFloat = 44
    }

    init(file: FileAttachment, media: FileAttachment.Media, size: CGSize? = nil, download: @escaping () -> Void = {}) {
        self.file = file
        self.media = media
        self.size = size
        self.download = download
        // A photo already loaded shows at once, so a row recreated while scrolling never blinks.
        _image = State(initialValue: file.canOpen ? PhotoCache.shared.image(for: file) : nil)
        _preview = State(initialValue: UIImage(data: media.preview))
    }

    /// The outline's corner radius, for a photo or a video.
    static func cornerRadius(for kind: FileAttachment.Media.Kind) -> CGFloat { Metrics.cornerRadius }

    private var aspectRatio: Double { Self.aspectRatio(of: media) }

    private static func aspectRatio(of media: FileAttachment.Media) -> Double {
        min(max(media.aspectRatio, Metrics.aspectRange.lowerBound), Metrics.aspectRange.upperBound)
    }

    /// The size it is shown at on its own: its proportions, as large as fits the limits.
    static func size(for media: FileAttachment.Media) -> CGSize {
        let ratio = aspectRatio(of: media)
        let width = min(Metrics.maxWidth, Metrics.maxHeight * ratio)
        return CGSize(width: width, height: width / ratio)
    }

    private var isNarrow: Bool { (size?.width ?? .infinity) < Metrics.narrowWidth }

    /// Its own proportions as large as fits the limits, or exactly the size it is given.
    @ViewBuilder private var frame: some View {
        if let size {
            Color.clear.frame(width: size.width, height: size.height)
        } else {
            Color.clear
                .aspectRatio(aspectRatio, contentMode: .fit)
                .frame(maxWidth: Metrics.maxWidth, maxHeight: Metrics.maxHeight)
        }
    }

    var body: some View {
        frame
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
                    MediaStatusButton(status: status, download: download,
                                      diameter: isNarrow ? Metrics.narrowButtonDiameter : MediaStatusButton.standardDiameter)
                }
            }
            // On a narrow card the size goes to the bottom corner: both pills in a row don't fit,
            // and one under the other would run into the button.
            .overlay(alignment: .topLeading) {
                MessagePills(isNarrow ? pills.filter { $0.id != Self.sizePill } : pills)
                    .padding(Metrics.badgeInset)
            }
            .overlay(alignment: .bottomLeading) {
                if isNarrow {
                    MessagePills(pills.filter { $0.id == Self.sizePill })
                        .padding(Metrics.badgeInset)
                }
            }
            // A soft shadow under the picture, drawn by a shape behind it so the picture itself
            // stays sharp.
            .background {
                RoundedRectangle(cornerRadius: Metrics.cornerRadius, style: .continuous)
                    .fill(.black)
                    .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
            }
            .task(id: file.canOpen ? file.url : nil) { await loadImage() }
    }

    private static let sizePill = "size"

    /// A video's length, then the size of anything waiting for a tap to download.
    private var pills: [MessagePills.Pill] {
        var pills: [MessagePills.Pill] = []
        if let duration = media.duration, media.kind == .video {
            pills.append(.init(id: "length", text: MessagePills.length(duration)))
        }
        if file.state == .offered {
            pills.append(.init(id: Self.sizePill, text: FileContent.sizeText(file.size)))
        }
        return pills
    }

    private var status: MediaStatusButton.Status? {
        switch file.state {
        case .offered: .download(size: file.size)
        case .downloading: .loading
        case .ready: media.kind == .video ? .play : nil
        case .unavailable: .unavailable(noun: file.noun)
        }
    }

    /// Loads the photo off the main thread, at the size it is shown, once it is on this device.
    private func loadImage() async {
        guard image == nil, file.canOpen else { return }
        let pixels = Int(max(Metrics.maxWidth, Metrics.maxHeight) * displayScale)
        image = await PhotoCache.shared.load(file, maxPixelSize: pixels, isVideo: media.kind == .video)
    }
}

/// Short labels side by side over the top-leading corner of a picture, such as a video's length
/// (“0:22”, “1:02:05”) and the size of media waiting to be downloaded (“24 MB”). Each is white on
/// a small dark translucent capsule, like a video's length in Photos: plain rather than glass, so
/// it reads the same over any picture. Any pill that comes or goes fades on the gentle curve, and
/// the ones after it slide into place; with Reduce Motion they only fade. They only show:
/// VoiceOver reads the same with the message, and taps pass through to the message.
struct MessagePills: View {
    /// One label; its id keeps it the same pill while its text changes.
    struct Pill: Identifiable, Equatable {
        let id: String
        let text: String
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
                    .background(.black.opacity(0.45), in: .capsule)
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
