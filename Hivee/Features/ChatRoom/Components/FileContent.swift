#if os(iOS)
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
/// preview fades in.
struct FileContent: View {
    let file: FileAttachment
    var download: () -> Void = {}
    @State private var picture: FileThumbnail?
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The widest the name's column gets; it grows with the user's text size, so longer words still
    /// fit a line.
    @ScaledMetric(relativeTo: .footnote) private var width: CGFloat = 140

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
        static let nameSpacing: CGFloat = 6
    }

    init(file: FileAttachment, download: @escaping () -> Void = {}) {
        self.file = file
        self.download = download
        // One already made shows at once, so a row recreated while scrolling never blinks.
        _picture = State(initialValue: FileThumbnails.shared.cached(for: file, side: Self.pictureSide))
    }

    static func sizeText(_ size: Int64) -> String {
        size.formatted(.byteCount(style: .file))
    }

    private var isWaiting: Bool { file.state == .offered || file.state == .downloading }

    var body: some View {
        VStack(spacing: Metrics.nameSpacing) {
            pictureView
                .frame(width: Self.pictureSide, height: Self.pictureSide)
            VStack(spacing: 1) {
                Text(file.name)
                    .font(.footnote)
                    .lineLimit(2)
                    .truncationMode(.middle)
                Text(Self.sizeText(file.size))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .foregroundStyle(.primary)
            // As wide as the name needs, up to a column a little wider than the picture, so a file
            // with a short name lines up with the bubbles around it.
            .frame(maxWidth: max(width, Self.pictureSide))
        }
        .task(id: FileThumbnails.key(for: file, side: Self.pictureSide)) { await loadPicture() }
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
                    } else {
                        Image(uiImage: picture.image)
                            .resizable()
                            .scaledToFit()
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
            .opacity(isWaiting ? Metrics.waitingOpacity : 1)
            if isWaiting {
                MediaStatusButton(status: file.state == .offered ? .download(size: file.size) : .loading,
                                  download: download, diameter: Metrics.buttonDiameter)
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

/// A file's picture: a preview of the file itself, or an icon for its type.
struct FileThumbnail: Equatable {
    let image: UIImage
    /// A preview of the file (a page, an image) rather than its type's icon.
    let isPreview: Bool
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
        let thumbnail = FileThumbnail(image: representation.uiImage, isPreview: representation.type == .thumbnail)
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
