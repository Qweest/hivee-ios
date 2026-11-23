import Foundation

#if DEBUG || SWIFT_PACKAGE
/// Deterministic sample data for previews and isolated tests only.
extension Room {
    /// A small fixed set, so previews and tests get the same rooms every time.
    static let fixtureEmojis = ["🍋", "🌿", "🪐", "🦊", "🌊", "🍑", "🪴", "🐳", "🌼", "🍵", "🎨", "🦋"]

    static func fixtures(count: Int) -> [Room] {
        (0..<max(0, count)).map { index in
            Room(
                id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index + 1))!,
                createdAt: Date(timeIntervalSince1970: Double(index)),
                name: RoomNameGenerator.name(at: index),
                emoji: fixtureEmojis[index % fixtureEmojis.count],
                paletteIndex: index % paletteCount
            )
        }
    }
}
#endif
