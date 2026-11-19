import Foundation

#if DEBUG || SWIFT_PACKAGE
/// Deterministic sample data for previews and isolated tests only.
extension Room {
    static func fixtures(count: Int) -> [Room] {
        (0..<max(0, count)).map { index in
            Room(
                id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", index + 1))!,
                createdAt: Date(timeIntervalSince1970: Double(index)),
                name: RoomNameGenerator.fixture(at: index),
                emoji: emojis[index % emojis.count],
                paletteIndex: index % paletteCount
            )
        }
    }
}
#endif
