// Prints the text of the first QR code found in an image, for the two-simulator engine test.
// Usage: swift scripts/read-qr.swift <image>
import CoreImage
import Foundation

guard CommandLine.arguments.count == 2,
      let image = CIImage(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])) else {
    FileHandle.standardError.write(Data("Usage: read-qr.swift <image>\n".utf8))
    exit(2)
}
let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                          options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
guard let code = detector?.features(in: image).compactMap({ ($0 as? CIQRCodeFeature)?.messageString }).first else {
    FileHandle.standardError.write(Data("No QR code found.\n".utf8))
    exit(1)
}
print(code)
