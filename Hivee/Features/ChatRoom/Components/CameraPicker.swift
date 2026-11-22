#if os(iOS)
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The system camera, full screen, for taking one photo or video to send: iOS's own camera screen,
/// with its switch between photo and video, flash, zoom and front camera, and its own Retake and
/// Use buttons. SwiftUI and the photo picker have no camera of their own, so it is UIKit's image
/// picker with the camera as its source. Videos stop at five minutes. Nothing taken is saved to
/// the photo library: it only goes into the chat.
struct CameraPicker: UIViewControllerRepresentable {
    /// What was taken: a photo, or a video in a temporary file.
    enum Capture {
        case photo(UIImage)
        case video(URL)
    }

    /// The longest video the camera records, so compressing and sending stay reasonable.
    static let maxVideoDuration: TimeInterval = 5 * 60

    /// Whether this device has a camera the app can use.
    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var captured: (Capture) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = UIImagePickerController.availableMediaTypes(for: .camera) ?? [UTType.image.identifier]
        picker.videoMaximumDuration = Self.maxVideoDuration
        // The best the camera records; Hivee compresses it for sending like any picked video.
        picker.videoQuality = .typeHigh
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let url = info[.mediaURL] as? URL {
                parent.captured(.video(url))
            } else if let image = info[.originalImage] as? UIImage {
                parent.captured(.photo(image))
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
#endif
