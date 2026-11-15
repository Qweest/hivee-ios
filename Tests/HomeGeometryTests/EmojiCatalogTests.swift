import XCTest
@testable import RoomBubbleGeometry

final class EmojiCatalogTests: XCTestCase {
    func testCatalogHoldsEveryGroupWithoutSkinTonesOrComponents() {
        let groups = Set(EmojiCatalog.all.map(\.group))
        XCTAssertEqual(groups, ["Smileys & Emotion", "People & Body", "Animals & Nature", "Food & Drink",
                                "Travel & Places", "Activities", "Objects", "Symbols", "Flags"])
        XCTAssertGreaterThan(EmojiCatalog.all.count, 1800)
        XCTAssertEqual(Set(EmojiCatalog.all.map(\.emoji)).count, EmojiCatalog.all.count)
        let tones: ClosedRange<UInt32> = 0x1F3FB...0x1F3FF
        XCTAssertFalse(EmojiCatalog.all.contains { $0.emoji.unicodeScalars.contains { tones.contains($0.value) } })
        XCTAssertTrue(EmojiCatalog.all.allSatisfy { !$0.name.isEmpty && $0.emoji.count == 1 })
        XCTAssertEqual(EmojiCatalog.all.first { $0.emoji == "🦊" }?.name, "fox")
    }

    func testNewRoomsGetFriendlyEmojiOnly() {
        let pool = Set(EmojiCatalog.forNewRooms)
        XCTAssertGreaterThan(pool.count, 500)
        for emoji in ["🦊", "🍋", "🚲", "🎨", "🪴", "😎", "❤️", "👋", "⏰", "⌛"] { XCTAssertTrue(pool.contains(emoji), emoji) }
        for emoji in ["😡", "🤮", "💀", "🖕", "👮", "🇺🇦", "🔣", "💉", "🔫", "⚰️", "🍆", "🦠", "⛪", "🕐", "🕧", "🧻"] {
            XCTAssertFalse(pool.contains(emoji), emoji)
        }
        XCTAssertTrue(pool.allSatisfy { $0.first?.isRoomEmoji == true })
    }

    func testEveryExcludedOrFriendlyEmojiExists() {
        let names = Set(EmojiCatalog.all.map(\.name))
        XCTAssertTrue(EmojiCatalog.excludedNames.subtracting(names).isEmpty,
                      "\(EmojiCatalog.excludedNames.subtracting(names))")
        let subgroups = Set(EmojiCatalog.all.map(\.subgroup))
        XCTAssertTrue(EmojiCatalog.excludedSubgroups.isSubset(of: subgroups))
        let emoji = Set(EmojiCatalog.all.map(\.emoji))
        XCTAssertTrue(EmojiCatalog.friendly.subtracting(emoji).isEmpty, "\(EmojiCatalog.friendly.subtracting(emoji))")
    }

    func testNewRoomsDrawTheirEmojiFromThePool() {
        let pool = Set(EmojiCatalog.forNewRooms)
        for _ in 0..<50 { XCTAssertTrue(pool.contains(Room.random().emoji)) }
    }
}
