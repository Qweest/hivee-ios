#if os(iOS)
import CoreText
import QuickLookThumbnailing
import SwiftUI
import UIKit

/// A file as it sits in the conversation, like a file in the Files app: its picture, with its name
/// and size centered under it, and no bubble. The picture is a preview of the file itself once it is
/// on this device (a document's first page, an image), or the system's icon for its type: before it
/// is downloaded, when it can't be on this device, or when the system has no preview for it. Every
/// file takes the same space, so nothing moves when its preview arrives.
///
/// Waiting to be downloaded, the icon dims and the glass download button sits in its middle; while
/// it downloads, the button's arrow becomes a spinner; once it is here, the button goes and the
/// preview fades in. One that can't be on this device keeps the dimmed icon with a crossed-out
/// cloud in the button, which explains when tapped.
struct FileContent: View {
    let file: FileAttachment
    var download: () -> Void = {}
    /// A card in a stack: drawn solid even while it waits, as cards overlap and a see-through one
    /// would show the ones under it.
    var isCard = false
    /// Its name and size under the picture; a card behind the top one of a stack shows only its
    /// picture.
    var showsDetails = true
    @State private var picture: FileThumbnail?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.messageMenu) private var menu
    /// The widest the name's column gets: the picture's width, so a long name never makes one file
    /// wider than the next and their pictures stay lined up. It grows with larger text, so words
    /// still fit a line.
    @ScaledMetric(relativeTo: .footnote) private var width: CGFloat = 96

    /// The square the picture fits in, which is also the outline the message lifts and starts from.
    static let pictureSide: CGFloat = 96
    /// The outline's corners, close to a document icon's.
    static let pictureCornerRadius: CGFloat = 14

    private enum Metrics {
        /// A downloadable file's icon shows dimmed behind the button.
        static let waitingOpacity: Double = 0.55
        /// The glass button, smaller than a photo's so the icon still shows around it.
        static let buttonDiameter: CGFloat = 40
        /// A preview of a document's page has slightly rounded corners and a hairline edge.
        static let pageCornerRadius: CGFloat = 4
        /// The corners of the system's document icons, which the lift follows.
        static let iconCornerRadius: CGFloat = 6
        static let nameSpacing: CGFloat = 6
    }

    init(file: FileAttachment, download: @escaping () -> Void = {}, isCard: Bool = false, showsDetails: Bool = true) {
        self.file = file
        self.download = download
        self.isCard = isCard
        self.showsDetails = showsDetails
        // One already made shows at once, so a row recreated while scrolling never blinks.
        _picture = State(initialValue: FileThumbnails.shared.cached(for: file, side: Self.pictureSide))
    }

    static func sizeText(_ size: Int64) -> String {
        size.formatted(.byteCount(style: .file))
    }

    /// Not on this device: waiting, downloading, or unable to be here. The icon dims under the button.
    private var isWaiting: Bool { file.state != .ready }

    private var buttonStatus: MediaStatusButton.Status {
        switch file.state {
        case .offered: .download(size: file.size)
        case .unavailable: .unavailable(noun: file.noun)
        case .downloading, .ready: .loading
        }
    }

    var body: some View {
        VStack(spacing: Metrics.nameSpacing) {
            pictureView
                .frame(width: Self.pictureSide, height: Self.pictureSide)
            if showsDetails { details }
        }
        .task(id: FileThumbnails.key(for: file, side: Self.pictureSide)) { await loadPicture() }
    }

    /// The name, and the size under it.
    private var details: some View {
        VStack(spacing: 1) {
            FileName(name: file.name, width: max(width, Self.pictureSide))
            Text(Self.sizeText(file.size))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(.primary)
        // As wide as the name needs, up to the picture's width, so a file with a short name lines
        // up with the bubbles around it.
        .frame(maxWidth: max(width, Self.pictureSide))
    }

    private var pictureView: some View {
        ZStack {
            Group {
                if let picture {
                    if picture.isPreview {
                        Image(uiImage: picture.image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(.rect(cornerRadius: Metrics.pageCornerRadius, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: Metrics.pageCornerRadius, style: .continuous)
                                    .strokeBorder(.separator, lineWidth: 0.5)
                            }
                            .modifier(PictureMenu(menu: menu, cornerRadius: Metrics.pageCornerRadius,
                                                  drawn: picture.drawnRect))
                    } else {
                        Image(uiImage: picture.image)
                            .resizable()
                            .scaledToFit()
                            .modifier(PictureMenu(menu: menu, cornerRadius: Metrics.iconCornerRadius,
                                                  drawn: picture.drawnRect, foldsCorner: true))
                    }
                } else {
                    // Until the system's icon is ready, a plain document of the same weight.
                    Image(systemName: "doc")
                        .font(.system(size: Self.pictureSide * 0.55, weight: .ultraLight))
                        .foregroundStyle(.secondary)
                }
            }
            .id(picture?.isPreview)
            .transition(.opacity)
            .opacity(isWaiting && !isCard ? Metrics.waitingOpacity : 1)
            if isWaiting {
                MediaStatusButton(status: buttonStatus, download: download, diameter: Metrics.buttonDiameter)
                    .transition(.opacity)
            }
        }
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: picture?.isPreview)
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: isWaiting)
    }

    private func loadPicture() async {
        let loaded = await FileThumbnails.shared.load(for: file, side: Self.pictureSide, scale: displayScale)
        if loaded != picture { picture = loaded }
    }
}

/// The message's long-press menu on a file's picture, lifting exactly what is drawn (the page, not
/// the square image it sits in), so no empty corners show around it and the name stays in place.
private struct PictureMenu: ViewModifier {
    let menu: MessageMenuItems?
    let cornerRadius: CGFloat
    /// The drawn part of the image, as fractions of it.
    let drawn: CGRect
    /// Whether the outline follows a document icon's folded top corner.
    var foldsCorner = false

    func body(content: Content) -> some View {
        if let menu {
            content
                .contentShape(.contextMenuPreview,
                              DrawnShape(drawn: drawn, cornerRadius: cornerRadius, foldsCorner: foldsCorner))
                .contextMenu { menu.items() }
        } else {
            content
        }
    }
}

/// A rounded rectangle over part of its frame, given as fractions of it; or, for a document icon,
/// the page's outline with its top trailing corner cut away where the page folds.
private struct DrawnShape: Shape {
    let drawn: CGRect
    let cornerRadius: CGFloat
    var foldsCorner = false

    /// How far along the top and down the side the fold cuts, as a share of the page's width, as
    /// in the system's document icons.
    private static let fold: CGFloat = 0.3

    func path(in rect: CGRect) -> Path {
        let part = CGRect(x: rect.minX + drawn.minX * rect.width, y: rect.minY + drawn.minY * rect.height,
                          width: drawn.width * rect.width, height: drawn.height * rect.height)
        guard foldsCorner else {
            return RoundedRectangle(cornerRadius: cornerRadius, style: .continuous).path(in: part)
        }
        let cut = part.width * Self.fold, radius = min(cornerRadius, part.width / 4)
        var path = Path()
        path.move(to: CGPoint(x: part.minX + radius, y: part.minY))
        path.addLine(to: CGPoint(x: part.maxX - cut, y: part.minY))
        path.addLine(to: CGPoint(x: part.maxX, y: part.minY + cut))
        path.addArc(tangent1End: CGPoint(x: part.maxX, y: part.maxY), tangent2End: CGPoint(x: part.minX, y: part.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: part.minX, y: part.maxY), tangent2End: CGPoint(x: part.minX, y: part.minY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: part.minX, y: part.minY), tangent2End: CGPoint(x: part.maxX, y: part.minY), radius: radius)
        path.closeSubpath()
        return path
    }
}

/// A file's picture: a preview of the file itself, or an icon for its type.
struct FileThumbnail: Equatable {
    let image: UIImage
    /// A preview of the file (a page, an image) rather than its type's icon.
    let isPreview: Bool
    /// The part of the image that isn't transparent, as fractions of it: the system draws a type's
    /// icon as a page in the middle of a square image.
    var drawnRect = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// The smallest rectangle holding the image's visible pixels, as fractions of its size.
    static func drawnRect(of image: UIImage) -> CGRect {
        guard let cg = image.cgImage else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        let width = cg.width, height = cg.height
        var alpha = [UInt8](repeating: 0, count: width * height)
        guard let context = CGContext(data: &alpha, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
        else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width where alpha[y * width + x] > 24 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return CGRect(x: 0, y: 0, width: 1, height: 1) }
        // Rows in the buffer run top to bottom, as in the image.
        return CGRect(x: CGFloat(minX) / CGFloat(width), y: CGFloat(minY) / CGFloat(height),
                      width: CGFloat(maxX - minX + 1) / CGFloat(width), height: CGFloat(maxY - minY + 1) / CGFloat(height))
    }
}

/// Pictures of files made by the system, kept while memory allows. A file on this device gets the
/// best the system can make: a preview of its content, or its type's icon. A file that isn't on
/// this device gets its type's icon from an empty stand-in with the same extension, since the system
/// draws icons only for a file it can look at; the stand-in holds nothing of the file.
final class FileThumbnails: @unchecked Sendable {
    static let shared = FileThumbnails()
    private let pictures = NSCache<NSString, Box>()

    private final class Box {
        let thumbnail: FileThumbnail
        init(_ thumbnail: FileThumbnail) { self.thumbnail = thumbnail }
    }

    /// One key per picture: the file's own copy, or its type's icon. A deleted file's name can be
    /// reused by a later one, so a copy's key includes the engine's file id.
    static func key(for file: FileAttachment, side: CGFloat) -> String {
        if file.canOpen, let url = file.url {
            return "file|\(file.fileID.map(String.init) ?? "local")|\(url.path)|\(Int(side))"
        }
        return "icon|\(extensionOf(file).lowercased())|\(Int(side))"
    }

    private static func extensionOf(_ file: FileAttachment) -> String {
        URL(fileURLWithPath: file.name).pathExtension
    }

    func cached(for file: FileAttachment, side: CGFloat) -> FileThumbnail? {
        pictures.object(forKey: Self.key(for: file, side: side) as NSString)?.thumbnail
    }

    func load(for file: FileAttachment, side: CGFloat, scale: CGFloat) async -> FileThumbnail? {
        let key = Self.key(for: file, side: side) as NSString
        if let cached = pictures.object(forKey: key) { return cached.thumbnail }
        let url: URL
        let types: QLThumbnailGenerator.Request.RepresentationTypes
        if file.canOpen, let own = file.url {
            url = own
            types = .all
        } else {
            guard let standIn = Self.standIn(extension: Self.extensionOf(file)) else { return nil }
            url = standIn
            types = .icon
        }
        let request = QLThumbnailGenerator.Request(fileAt: url, size: CGSize(width: side, height: side),
                                                   scale: scale, representationTypes: types)
        guard let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
        else { return nil }
        let image = representation.uiImage
        let thumbnail = FileThumbnail(image: image, isPreview: representation.type == .thumbnail,
                                      drawnRect: FileThumbnail.drawnRect(of: image))
        pictures.setObject(Box(thumbnail), forKey: key)
        return thumbnail
    }

    /// An empty file with the given extension in the app's temporary folder, made once.
    private static func standIn(extension ext: String) -> URL? {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("FileIcons", isDirectory: true)
        let name = ext.isEmpty ? "file" : "file.\(ext)"
        let url = folder.appendingPathComponent(name)
        if FileManager.default.fileExists(atPath: url.path) { return url }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data().write(to: url)
            return url
        } catch {
            return nil
        }
    }
}

/// A file's name on up to two lines: wrapped where it would wrap, and if it is still longer, the
/// second line shortened in the middle, so the end of the name and its extension always show
/// (“Photos from the” / “weeken…name.zip”). SwiftUI shortens a name in the middle only on a single
/// line, so the first line's end is found here and each line is its own text.
private struct FileName: View {
    let name: String
    /// The widest the name's column gets.
    let width: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.legibilityWeight) private var legibilityWeight

    var body: some View {
        let lines = Self.lines(of: name, width: width, font: font)
        VStack(spacing: 0) {
            Text(lines.first)
            if let rest = lines.rest {
                Text(rest).truncationMode(.middle)
            }
        }
        .lineLimit(1)
        .font(.footnote)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
    }

    /// The footnote font at the user's text size, as SwiftUI draws it.
    private var font: UIFont {
        let traits = UITraitCollection(traitsFrom: [
            UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize)),
            UITraitCollection(legibilityWeight: legibilityWeight == .bold ? .bold : .regular),
        ])
        return UIFont.preferredFont(forTextStyle: .footnote, compatibleWith: traits)
    }

    /// The name split where the system would end its first line at this width; no rest when it
    /// fits on one line.
    static func lines(of name: String, width: CGFloat, font: UIFont) -> (first: String, rest: String?) {
        let text = NSAttributedString(string: name, attributes: [.font: font])
        let typesetter = CTTypesetterCreateWithAttributedString(text)
        // A point to spare, so a first line measured as just fitting never gets shortened itself.
        let count = CTTypesetterSuggestLineBreak(typesetter, 0, Double(width) - 1)
        let utf16 = name.utf16
        guard count > 0, count < utf16.count,
              let end = utf16.index(utf16.startIndex, offsetBy: count).samePosition(in: name) else {
            return (name, nil)
        }
        let first = String(name[..<end]).trimmingCharacters(in: .whitespaces)
        return (first, String(name[end...]))
    }
}

#if DEBUG
/// Files in every state, on the room's color: one of the user's that is here (a page preview), the
/// other person's waiting and downloading, an unknown type, and one with a long name.
struct FileContentGallery: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(alignment: .top, spacing: 16) {
                    FileContent(file: FileAttachment(fileID: 1, name: "Trip plan.pdf", size: 2_400_000,
                                                     url: DemoMessages.pdfFile(), state: .ready))
                    FileContent(file: FileAttachment(fileID: 2, name: "Photos from the weekend with a long name.zip",
                                                     size: 640_000_000, state: .offered))
                }
                HStack(alignment: .top, spacing: 16) {
                    FileContent(file: FileAttachment(fileID: 3, name: "notes.txt", size: 1_200, state: .downloading))
                    FileContent(file: FileAttachment(fileID: 4, name: "Budget 2026.numbers", size: 184_000, state: .unavailable))
                }
                HStack(alignment: .top, spacing: 16) {
                    FileContent(file: FileAttachment(fileID: 5, name: "backup.hivee", size: 42_000, state: .offered))
                    FileContent(file: FileAttachment(fileID: 6, name: "Slides.key", size: 18_500_000, state: .ready))
                }
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .background(PreviewRoomColor())
    }
}

#Preview("Files") { FileContentGallery() }
#Preview("Files, dark, large text", traits: .darkLargeText()) { FileContentGallery() }
#endif
#endif
