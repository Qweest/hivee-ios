import XCTest
import CoreImage
@testable import ChatRoomCore

final class QRCodeImageTests: XCTestCase {
    func testCodeReadsBackAsTheInviteLink() throws {
        let link = "hivee://invite?link=aHR0cHM6Ly9zbXAuZXhhbXBsZS9pI3Nob3J0"
        let image = try XCTUnwrap(QRCodeImage.make(for: link))
        XCTAssertEqual(image.width, image.height)
        // Scale up, as the screen does, so the detector sees clear modules.
        let scaled = CIImage(cgImage: image).samplingNearest().transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let detector = try XCTUnwrap(CIDetector(ofType: CIDetectorTypeQRCode, context: nil,
                                                options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
        let messages = detector.features(in: scaled).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
        XCTAssertEqual(messages, [link])
    }

    func testShortLinksMakeSmallerCodes() throws {
        let short = try XCTUnwrap(QRCodeImage.make(for: "hivee://invite?link=" + String(repeating: "a", count: 60)))
        let full = try XCTUnwrap(QRCodeImage.make(for: "hivee://invite?link=" + String(repeating: "a", count: 600)))
        XCTAssertLessThan(short.width, full.width)
    }
}
