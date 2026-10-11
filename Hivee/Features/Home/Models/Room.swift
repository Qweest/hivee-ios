import Foundation

struct Room: Identifiable, Equatable, Codable {
    let id: UUID
    let createdAt: Date
    let name: String
    let emoji: String
    /// Encoded local image bytes; nil keeps the emoji avatar.
    let photo: Data?
    let paletteIndex: Int

    init(id: UUID, createdAt: Date, name: String, emoji: String, photo: Data? = nil, paletteIndex: Int) {
        self.id = id
        self.createdAt = createdAt
        self.name = name
        self.emoji = emoji
        self.photo = photo
        self.paletteIndex = paletteIndex
    }

    static let emojis = ["🍋", "🌿", "🪐", "🦊", "🌊", "🍑", "🪴", "🐳", "🌼", "🍵", "🎨", "🦋"]

    static func random(createdAt: Date = Date(), excludingNames: Set<String> = []) -> Room {
        Room(id: UUID(), createdAt: createdAt, name: RoomNameGenerator.random(excluding: excludingNames),
                 emoji: emojis.randomElement()!, paletteIndex: Int.random(in: 0..<8))
    }
}
