import XCTest
@testable import ChatRoomCore

final class EmojiOnlyTests: XCTestCase {
    func testCountsUpToThreeEmoji() {
        XCTAssertEqual(EmojiOnly.count(in: "🙌"), 1)
        XCTAssertEqual(EmojiOnly.count(in: "😂😂"), 2)
        XCTAssertEqual(EmojiOnly.count(in: "🍋 🌿 🪐"), 3)
        XCTAssertNil(EmojiOnly.count(in: "🍋🌿🪐🦊"))
    }

    func testCountsComposedEmojiAsOne() {
        XCTAssertEqual(EmojiOnly.count(in: "👨‍👩‍👧‍👦"), 1)
        XCTAssertEqual(EmojiOnly.count(in: "👍🏽"), 1)
        XCTAssertEqual(EmojiOnly.count(in: "🇺🇦"), 1)
        XCTAssertEqual(EmojiOnly.count(in: "❤️"), 1)
        XCTAssertEqual(EmojiOnly.count(in: "1️⃣"), 1)
    }

    func testRejectsTextAndPlainSymbols() {
        XCTAssertNil(EmojiOnly.count(in: ""))
        XCTAssertNil(EmojiOnly.count(in: "  "))
        XCTAssertNil(EmojiOnly.count(in: "Yes 🙌"))
        XCTAssertNil(EmojiOnly.count(in: "1"))
        XCTAssertNil(EmojiOnly.count(in: "#"))
        XCTAssertNil(EmojiOnly.count(in: "©"))
        XCTAssertNil(EmojiOnly.count(in: ":)"))
    }
}
