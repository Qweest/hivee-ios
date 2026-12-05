import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Turns a photo from the library into what is sent: a JPEG no longer than 2048 pixels on its
/// long side, and a small JPEG preview to carry inline in the message. HEIC, PNG and other formats
/// become JPEG, the photo is turned upright, and a Live Photo or animation sends its first frame.
nonisolated enum PhotoCompression {
    static let maxPixelSize = 2048
    static let quality = 0.8
    /// The preview is sent as a data URI inside the message, which the engine limits; SimpleX's
    /// apps keep it under 14,000 characters, and so does Hivee.
    static let maxPreviewCharacters = 14_000
    static let previewPixelSizes = [256, 192, 128, 96]
    static let previewQuality = 0.6

    /// The photo ready to send; nil if the data is not an image.
    static func compress(_ data: Data) -> PickedPhoto? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = thumbnail(source, maxPixelSize: maxPixelSize),
              let full = jpeg(image, quality: quality), let preview = preview(from: source) else { return nil }
        return PickedPhoto(data: full, preview: preview, aspectRatio: Double(image.width) / Double(image.height))
    }

    /// The inline preview of an image, such as a video's frame; nil if it can't be made.
    static func preview(of image: CGImage) -> Data? {
        guard let data = jpeg(image, quality: 0.9), let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return preview(from: source)
    }

    /// The inline preview of image data in any format, such as a page's picture; nil if it isn't
    /// an image.
    static func preview(of data: Data) -> Data? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap(preview(from:))
    }

    /// The largest preview that still fits inline.
    private static func preview(from source: CGImageSource) -> Data? {
        let previews = previewPixelSizes.lazy.compactMap { size in
            thumbnail(source, maxPixelSize: size).flatMap { jpeg($0, quality: previewQuality) }
        }
        return previews.first { previewCharacters($0) <= maxPreviewCharacters }
    }

    /// The preview's length as a data URI: base64 grows it by a third.
    private static func previewCharacters(_ preview: Data) -> Int {
        "data:image/jpg;base64,".count + (preview.count + 2) / 3 * 4
    }

    private static func thumbnail(_ source: CGImageSource, maxPixelSize: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary)
    }

    private static func jpeg(_ image: CGImage, quality: Double) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}
