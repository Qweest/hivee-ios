import XCTest
@testable import ChatRoomGeometry

final class EmojiScatterTests: XCTestCase {
    private let phone = CGSize(width: 402, height: 874)

    func testScatterIsStablePerRoomAndDiffersBetweenRooms() {
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let other = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let seed = EmojiScatter.seed(for: id)
        XCTAssertEqual(seed, EmojiScatter.seed(for: id))
        XCTAssertEqual(EmojiScatter.stamps(in: phone, seed: seed), EmojiScatter.stamps(in: phone, seed: seed))
        XCTAssertNotEqual(EmojiScatter.stamps(in: phone, seed: seed),
                          EmojiScatter.stamps(in: phone, seed: EmojiScatter.seed(for: other)))
    }

    func testStampsCoverTheCanvasWithVariedSizesAndSpacing() {
        let stamps = EmojiScatter.stamps(in: phone, seed: 42)
        XCTAssertGreaterThan(stamps.count, 25)
        let bleed = EmojiScatter.maximumSize / 2
        for stamp in stamps {
            XCTAssertTrue((EmojiScatter.minimumSize...EmojiScatter.maximumSize).contains(stamp.size))
            XCTAssertLessThanOrEqual(abs(stamp.rotationDegrees), EmojiScatter.maximumRotationDegrees)
            XCTAssertTrue(CGRect(origin: .zero, size: phone).insetBy(dx: -bleed, dy: -bleed).contains(stamp.center))
        }
        XCTAssertGreaterThan((stamps.map(\.size).max() ?? 0) - (stamps.map(\.size).min() ?? 0), 25)
        for (index, a) in stamps.enumerated() {
            for b in stamps[(index + 1)...] {
                let distance = hypot(a.center.x - b.center.x, a.center.y - b.center.y)
                XCTAssertGreaterThanOrEqual(distance, (a.size + b.size) / 2 * EmojiScatter.spacingFactor - 0.001)
            }
        }
        // Every quadrant gets some emoji: no large empty regions.
        for quadrant in [CGRect(x: 0, y: 0, width: 201, height: 437), CGRect(x: 201, y: 0, width: 201, height: 437),
                         CGRect(x: 0, y: 437, width: 201, height: 437), CGRect(x: 201, y: 437, width: 201, height: 437)] {
            XCTAssertTrue(stamps.contains { quadrant.contains($0.center) })
        }
    }

    func testEmptyCanvasHasNoStamps() {
        XCTAssertTrue(EmojiScatter.stamps(in: .zero, seed: 1).isEmpty)
    }
}
