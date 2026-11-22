import AVFoundation
import CoreGraphics
import CoreTransferable
import UniformTypeIdentifiers

/// Turns a video from the library into what is sent: an MP4 at most 1280 by 720 (H.264, metadata
/// such as location removed, arranged to start playing before it has all arrived), its first
/// frame as the inline preview, and its length. A video already smaller keeps its size.
nonisolated enum VideoCompression {
    static let preset = AVAssetExportPreset1280x720
    /// The frame is taken at most this big, then made into a preview like a photo's.
    static let frameSize = CGSize(width: 512, height: 512)

    /// The video ready to send, in a temporary file; nil if it can't be compressed.
    static func compress(_ source: URL) async -> PickedVideo? {
        let output = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).mp4")
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: preset),
              let duration = try? await asset.load(.duration) else { return nil }
        session.metadataItemFilter = .forSharing()
        session.shouldOptimizeForNetworkUse = true
        // Exactly the source's length: a screen recording measured 22.5 s came out 27 s long, its
        // last frame held, when exported whole.
        session.timeRange = CMTimeRange(start: .zero, duration: duration)
        do {
            try await session.export(to: output, as: .mp4)
            let video = AVURLAsset(url: output)
            let generator = AVAssetImageGenerator(asset: video)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = frameSize
            let frame = try await generator.image(at: .zero).image
            guard let preview = PhotoCompression.preview(of: frame), frame.height > 0 else { throw CancellationError() }
            return PickedVideo(url: output, preview: preview, aspectRatio: Double(frame.width) / Double(frame.height),
                               duration: max(1, Int(duration.seconds.rounded())))
        } catch {
            try? FileManager.default.removeItem(at: output)
            return nil
        }
    }
}

/// A video from the photo library, as a temporary copy of the library's file, which is only
/// readable while it is being handed over.
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let copy = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).\(received.file.pathExtension)")
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}
