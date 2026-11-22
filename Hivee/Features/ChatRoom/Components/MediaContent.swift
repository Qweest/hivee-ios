#if os(iOS)
import ImageIO
import SwiftUI
import UIKit

/// A photo inside its bubble, inset by a thin rim of the bubble's color, its corners following the
/// bubble's at the same distance; the tail is the bubble's own. Its size comes from the photo's
/// proportions from the first frame, so nothing moves as it loads: until the photo
/// is on this device the blurred preview from the message shows, and the photo fades in over it.
/// A photo that is not on this device yet has the media status control in the middle: a download
/// button for a large photo, or the spinner while it downloads.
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
        static let inset: CGFloat = 4
        /// The bubble's corner radius less the rim, so the rim is even all the way round.
        static let cornerRadius: CGFloat = MessageBubble.cornerRadius - inset
        /// Proportions beyond these (panoramas, long screenshots) are cropped to them.
        static let aspectRange: ClosedRange<Double> = 0.5...3
        static let previewBlur: CGFloat = 12
    }

    init(file: FileAttachment, media: FileAttachment.Media, download: @escaping () -> Void = {}) {
        self.file = file
        self.media = media
        self.download = download
        // A photo already loaded shows at once, so a row recreated while scrolling never blinks.
        _image = State(initialValue: file.url.flatMap { PhotoCache.shared.image(at: $0) })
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
                    if let image {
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
            .padding(Metrics.inset)
            .task(id: file.canOpen ? file.url : nil) { await loadImage() }
    }

    private var status: MediaStatusButton.Status? {
        switch file.state {
        case .offered: .download(size: file.size)
        case .downloading: .loading
        case .ready, .unavailable: nil
        }
    }

    /// Loads the photo off the main thread, at the size it is shown, once it is on this device.
    private func loadImage() async {
        guard image == nil, file.canOpen, let url = file.url else { return }
        let pixels = Int(max(Metrics.maxWidth, Metrics.maxHeight) * displayScale)
        image = await PhotoCache.shared.load(url, maxPixelSize: pixels)
    }
}

/// Photos decoded at the size they are shown, kept while memory allows, so scrolling back to one
/// shows it at once.
final class PhotoCache: @unchecked Sendable {
    static let shared = PhotoCache()
    private let images = NSCache<NSURL, UIImage>()

    func image(at url: URL) -> UIImage? { images.object(forKey: url as NSURL) }

    func load(_ url: URL, maxPixelSize: Int) async -> UIImage? {
        if let cached = image(at: url) { return cached }
        let loaded = await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                  ] as CFDictionary) else { return nil }
            return UIImage(cgImage: image)
        }.value
        if let loaded { images.setObject(loaded, forKey: url as NSURL) }
        return loaded
    }
}
#endif
