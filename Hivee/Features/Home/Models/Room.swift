import Foundation

struct Room: Identifiable, Hashable, Codable {
    let id: UUID
    let createdAt: Date
    let name: String
    let emoji: String
    /// Encoded local image bytes; nil keeps the emoji avatar.
    let photo: Data?
    /// The room's color, as a place in the app's palette of `paletteCount` colors.
    let paletteIndex: Int
    static let paletteCount = 12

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

    /// The same room with a new name, emoji or color.
    func edited(name: String? = nil, emoji: String? = nil, paletteIndex: Int? = nil) -> Room {
        Room(id: id, createdAt: createdAt, name: name ?? self.name, emoji: emoji ?? self.emoji, photo: photo,
             paletteIndex: paletteIndex ?? self.paletteIndex)
    }

    /// A typed name as the room keeps it: without spaces or new lines around it and at most
    /// `maxNameLength` characters; nil when nothing is left, so the room keeps its current name.
    static func validName(_ text: String) -> String? {
        let name = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    /// A small fixed set for previews and tests, which need the same rooms every time. New rooms
    /// get theirs from `EmojiCatalog.forNewRooms`.
    static let emojis = ["🍋", "🌿", "🪐", "🦊", "🌊", "🍑", "🪴", "🐳", "🌼", "🍵", "🎨", "🦋"]

    static func random(createdAt: Date = Date(), excludingNames: Set<String> = []) -> Room {
        Room(id: UUID(), createdAt: createdAt, name: RoomNameGenerator.random(excluding: excludingNames),
                 emoji: EmojiCatalog.forNewRooms.randomElement() ?? emojis[0], paletteIndex: Int.random(in: 0..<paletteCount))
    }
}

extension Character {
    /// Whether this is an emoji a room can show: drawn as an emoji by default, or made into one by
    /// a variation selector, skin tone or joiner.
    var isRoomEmoji: Bool {
        let scalars = unicodeScalars
        guard let first = scalars.first, first.properties.isEmoji else { return false }
        return first.properties.isEmojiPresentation || scalars.count > 1
    }
}
