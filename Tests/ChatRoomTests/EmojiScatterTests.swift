import XCTest
@testable import ChatRoomCore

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

    func testStampsUseTheSizeTiersAndGentleTilts() {
        let tiers = Set(EmojiScatter.sizeTiers.map(\.size))
        let bleed = EmojiScatter.maximumSize / 2
        for seed in UInt64(0)..<20 {
            let stamps = EmojiScatter.stamps(in: phone, seed: seed)
            XCTAssertGreaterThan(stamps.count, 15)
            for stamp in stamps {
                XCTAssertTrue(tiers.contains(stamp.size))
                XCTAssertLessThanOrEqual(abs(stamp.rotationDegrees), EmojiScatter.maximumRotationDegrees)
                XCTAssertTrue(CGRect(origin: .zero, size: phone).insetBy(dx: -bleed, dy: -bleed).contains(stamp.center))
            }
            XCTAssertGreaterThan(Set(stamps.map(\.size)).count, 1)
        }
    }

    func testStampsAreSpreadEvenlyWithoutOverlap() {
        for seed in UInt64(0)..<20 {
            let stamps = EmojiScatter.stamps(in: phone, seed: seed)
            // No two emojis overlap.
            for (index, a) in stamps.enumerated() {
                for b in stamps[(index + 1)...] {
                    XCTAssertGreaterThan(hypot(a.center.x - b.center.x, a.center.y - b.center.y), (a.size + b.size) / 2)
                }
            }
            // No large empty patches: every point on the screen is near some emoji's edge.
            var widestGap: CGFloat = 0
            for x in stride(from: CGFloat(0), through: phone.width, by: 8) {
                for y in stride(from: CGFloat(0), through: phone.height, by: 8) {
                    let gap = stamps.map { hypot($0.center.x - x, $0.center.y - y) - $0.size / 2 }.min() ?? .infinity
                    widestGap = max(widestGap, gap)
                }
            }
            // The widest gap grows with the spacing between emojis: under 93% of it.
            XCTAssertLessThanOrEqual(widestGap, EmojiScatter.areaPerStamp.squareRoot() * 0.93, "seed \(seed)")
        }
    }

    func testEmptyCanvasHasNoStamps() {
        XCTAssertTrue(EmojiScatter.stamps(in: .zero, seed: 1).isEmpty)
    }
}
