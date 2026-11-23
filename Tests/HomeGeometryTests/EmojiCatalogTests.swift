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
        // Each is drawn as an emoji: by default, or made into one by a variation selector, skin
        // tone or joiner.
        XCTAssertTrue(pool.allSatisfy { emoji in
            let scalars = emoji.unicodeScalars
            guard let first = scalars.first, first.properties.isEmoji else { return false }
            return first.properties.isEmojiPresentation || scalars.count > 1
        })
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

final class EmojiPickerCategoryTests: XCTestCase {
    func testCategoriesHoldEveryEmojiOnceInKeyboardOrder() {
        let categories = EmojiCatalog.categories
        XCTAssertEqual(categories.map(\.name), ["Smileys & People", "Animals & Nature", "Food & Drink", "Activities",
                                                "Travel & Places", "Objects", "Symbols", "Flags"])
        let emoji = categories.flatMap(\.entries).map(\.emoji)
        XCTAssertEqual(emoji.count, EmojiCatalog.all.count)
        XCTAssertEqual(Set(emoji), Set(EmojiCatalog.all.map(\.emoji)))
        XCTAssertTrue(categories.allSatisfy { !$0.entries.isEmpty })
        XCTAssertEqual(categories.first?.entries.first?.emoji, "😀")
    }

    func testPickerGridGivesEachCategoryWholeColumnsAndABlankOne() {
        let grid = EmojiCatalog.pickerGrid
        let categories = EmojiCatalog.categories
        XCTAssertEqual(grid.slots.count % grid.rows, 0)
        XCTAssertEqual(grid.slots.compactMap { $0?.emoji }, categories.flatMap(\.entries).map(\.emoji))
        for (index, category) in categories.enumerated() {
            let start = grid.startColumns[index]
            XCTAssertEqual(grid.slots[start * grid.rows]?.emoji, category.entries.first?.emoji, category.name)
            // The column before each category but the first is blank.
            if index > 0 {
                XCTAssertTrue(grid.slots[(start - 1) * grid.rows..<start * grid.rows].allSatisfy { $0 == nil }, category.name)
            }
            let columns = (category.entries.count + grid.rows - 1) / grid.rows
            let next = index + 1 < categories.count ? grid.startColumns[index + 1] : grid.columnCount
            XCTAssertEqual(next - start, columns + 1, category.name)
        }
    }

    func testPickerGridFindsEmojiAndCategoriesByColumn() {
        let grid = EmojiCatalog.pickerGrid
        let animals = EmojiCatalog.categories[1]
        let fox = animals.entries.firstIndex { $0.emoji == "🦊" }!
        XCTAssertEqual(grid.column(of: "🦊"), grid.startColumns[1] + fox / grid.rows)
        XCTAssertEqual(grid.column(of: "😀"), 0)
        XCTAssertNil(grid.column(of: "a"))
        XCTAssertEqual(grid.category(atColumn: 0), 0)
        XCTAssertEqual(grid.category(atColumn: grid.startColumns[1] - 1), 0)
        XCTAssertEqual(grid.category(atColumn: grid.startColumns[1]), 1)
        XCTAssertEqual(grid.category(atColumn: grid.columnCount - 1), EmojiCatalog.categories.count - 1)
    }
}
