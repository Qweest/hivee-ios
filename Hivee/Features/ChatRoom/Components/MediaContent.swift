#if os(iOS)
import AVFoundation
import ImageIO
import SwiftUI
import UIKit

/// A photo or video as the message itself, with no bubble: a photo in a polaroid's white paper frame
/// (`PolaroidFrame`), a video as its picture with rounded corners, lifted off the room by a soft
/// shadow, or a hairline edge in dark appearance. Its size comes from the photo's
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

    @Environment(\.colorScheme) private var colorScheme

    enum Metrics {
        /// The widest a photo or video gets, about two-thirds of a phone's width, frame included.
        static let maxWidth: CGFloat = 260
        static let maxHeight: CGFloat = 320
        /// A video's corners, the same as a bubble's.
        static let videoCornerRadius: CGFloat = MessageLook.bubbleCornerRadius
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

    /// The outline's corner radius: a polaroid's for a photo, a bubble's for a video.
    static func cornerRadius(for kind: FileAttachment.Media.Kind) -> CGFloat {
        kind == .photo ? PolaroidFrame.cornerRadius : Metrics.videoCornerRadius
    }

    private var isPhoto: Bool { media.kind == .photo }
    /// The picture's own corners: square inside a polaroid, rounded for a video.
    private var pictureCornerRadius: CGFloat { isPhoto ? PolaroidFrame.pictureCornerRadius : Metrics.videoCornerRadius }
    /// The frame's room around the picture, taken from the overall limits.
    private var frameSize: CGSize { isPhoto ? PolaroidFrame.extraSize : .zero }

    private var aspectRatio: Double { min(max(media.aspectRatio, Metrics.aspectRange.lowerBound), Metrics.aspectRange.upperBound) }

    var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .frame(maxWidth: Metrics.maxWidth - frameSize.width, maxHeight: Metrics.maxHeight - frameSize.height)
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
            .clipShape(.rect(cornerRadius: pictureCornerRadius, style: .continuous))
            .overlay {
                if let status {
                    MediaStatusButton(status: status, download: download)
                }
            }
            .overlay(alignment: .topLeading) {
                MessagePills(pills)
                    .padding(Metrics.badgeInset)
            }
            .modifier(PolaroidFrame(isOn: isPhoto))
            .modifier(VideoEdge(isOn: !isPhoto, cornerRadius: Metrics.videoCornerRadius, colorScheme: colorScheme))
            .task(id: file.canOpen ? file.url : nil) { await loadImage() }
    }

    /// A video's length, then the size of anything waiting for a tap to download.
    private var pills: [MessagePills.Pill] {
        var pills: [MessagePills.Pill] = []
        if let duration = media.duration, media.kind == .video {
            pills.append(.init(id: "length", text: MessagePills.length(duration)))
        }
        if file.state == .offered {
            pills.append(.init(id: "size", text: FileContent.sizeText(file.size)))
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

/// A photo in a polaroid: a warm white paper frame, thin at the top and sides and deep at the
/// bottom, with barely rounded corners and a soft shadow, as if a printed photo had been laid on
/// the room. In dark appearance the paper is a little darker, still light, so it doesn't glare.
/// Off, it leaves the photo as it is.
struct PolaroidFrame: ViewModifier {
    let isOn: Bool
    @Environment(\.colorScheme) private var colorScheme

    static let side: CGFloat = 10
    static let bottom: CGFloat = 34
    static let cornerRadius: CGFloat = 3
    /// The photo's corners inside the frame, almost square.
    static let pictureCornerRadius: CGFloat = 1
    /// How much wider and taller the frame makes the photo.
    static let extraSize = CGSize(width: 2 * side, height: side + bottom)
    /// Paper, a little warm; dimmer in dark appearance.
    static let paper = Color(red: 0.97, green: 0.96, blue: 0.93)
    static let darkPaper = Color(red: 0.76, green: 0.75, blue: 0.72)

    func body(content: Content) -> some View {
        if isOn {
            content
                .padding(EdgeInsets(top: Self.side, leading: Self.side, bottom: Self.bottom, trailing: Self.side))
                .background {
                    RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                        .fill(colorScheme == .dark ? Self.darkPaper : Self.paper)
                        // Close and fairly dark, as a print lying flat casts.
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1.5)
                }
        } else {
            content
        }
    }
}

/// A video's edge on the room: a soft shadow, or in dark appearance, where shadows barely show, a
/// hairline. Off, it leaves the picture as it is.
struct VideoEdge: ViewModifier {
    let isOn: Bool
    let cornerRadius: CGFloat
    let colorScheme: ColorScheme

    func body(content: Content) -> some View {
        if !isOn {
            content
        } else if colorScheme == .dark {
            content.overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 0.5)
            }
        } else {
            content.background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.black)
                    .shadow(color: .black.opacity(0.2), radius: 5, y: 2)
            }
        }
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
