import Foundation

struct Room: Identifiable, Hashable, Codable {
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

    /// The longest name a room can be given.
    static let maxNameLength = 40

    /// The same room with a new name or color.
    func edited(name: String? = nil, paletteIndex: Int? = nil) -> Room {
        Room(id: id, createdAt: createdAt, name: name ?? self.name, emoji: emoji, photo: photo,
             paletteIndex: paletteIndex ?? self.paletteIndex)
    }

    /// A typed name as the room keeps it: without spaces or new lines around it and at most
    /// `maxNameLength` characters; nil when nothing is left, so the room keeps its current name.
    static func validName(_ text: String) -> String? {
        let name = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    static let emojis = ["🍋", "🌿", "🪐", "🦊", "🌊", "🍑", "🪴", "🐳", "🌼", "🍵", "🎨", "🦋"]

    static func random(createdAt: Date = Date(), excludingNames: Set<String> = []) -> Room {
        Room(id: UUID(), createdAt: createdAt, name: RoomNameGenerator.random(excluding: excludingNames),
                 emoji: emojis.randomElement()!, paletteIndex: Int.random(in: 0..<8))
    }
}
