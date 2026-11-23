import Foundation

struct Room: Identifiable, Hashable, Codable {
    let id: UUID
    let createdAt: Date
    let name: String
    let emoji: String
    /// The room's color, as a place in the app's palette of `paletteCount` colors.
    let paletteIndex: Int
    static let paletteCount = 12

    /// The longest name a room can be given.
    static let maxNameLength = 40

    /// The same room with a new name, emoji or color.
    func edited(name: String? = nil, emoji: String? = nil, paletteIndex: Int? = nil) -> Room {
        Room(id: id, createdAt: createdAt, name: name ?? self.name, emoji: emoji ?? self.emoji,
             paletteIndex: paletteIndex ?? self.paletteIndex)
    }

    /// A typed name as the room keeps it: without spaces or new lines around it and at most
    /// `maxNameLength` characters; nil when nothing is left, so the room keeps its current name.
    static func validName(_ text: String) -> String? {
        let name = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(maxNameLength))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    static func random(createdAt: Date = Date(), excludingNames: Set<String> = []) -> Room {
        Room(id: UUID(), createdAt: createdAt, name: RoomNameGenerator.random(excluding: excludingNames),
             // The pool is never empty; the lemon only keeps this total.
             emoji: EmojiCatalog.forNewRooms.randomElement() ?? "🍋", paletteIndex: Int.random(in: 0..<paletteCount))
    }
}
