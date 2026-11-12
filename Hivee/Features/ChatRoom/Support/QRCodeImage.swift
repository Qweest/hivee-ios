import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

/// QR codes drawn by Core Image: black modules on white, one pixel per module, with the
/// standard quiet zone. Scale it up with nearest-neighbor sampling to keep the edges sharp.
nonisolated enum QRCodeImage {
    static func make(for text: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        // Medium error correction: tolerant of glare and screen moiré without growing the code much.
        filter.correctionLevel = "M"
        guard let image = filter.outputImage else { return nil }
        return CIContext(options: [.useSoftwareRenderer: false]).createCGImage(image, from: image.extent)
    }
}
