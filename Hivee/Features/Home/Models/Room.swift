import Foundation

struct Room: Identifiable, Hashable, Codable {
    let id: UUID
    let createdAt: Date
    let name: String
    let emoji: String
    /// The room's color, as a place in the app's palette of `paletteCount` colors.
    let paletteIndex: Int
    static let paletteCount = 12
    /// The room's emoji is scattered across its chat background; off leaves only its color.
    let showsBackgroundEmoji: Bool
    /// A black or white layer covers the room's background below its top, fading in from clear.
    let showsSolidOverlay: Bool

    /// The longest name a room can be given.
    static let maxNameLength = 40

    init(id: UUID, createdAt: Date, name: String, emoji: String, paletteIndex: Int,
         showsBackgroundEmoji: Bool = true, showsSolidOverlay: Bool = false) {
        self.id = id
        self.createdAt = createdAt
        self.name = name
        self.emoji = emoji
        self.paletteIndex = paletteIndex
        self.showsBackgroundEmoji = showsBackgroundEmoji
        self.showsSolidOverlay = showsSolidOverlay
    }

    /// The same room with a new name, emoji, color or background.
    func edited(name: String? = nil, emoji: String? = nil, paletteIndex: Int? = nil,
                showsBackgroundEmoji: Bool? = nil, showsSolidOverlay: Bool? = nil) -> Room {
        Room(id: id, createdAt: createdAt, name: name ?? self.name, emoji: emoji ?? self.emoji,
             paletteIndex: paletteIndex ?? self.paletteIndex,
             showsBackgroundEmoji: showsBackgroundEmoji ?? self.showsBackgroundEmoji,
             showsSolidOverlay: showsSolidOverlay ?? self.showsSolidOverlay)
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

extension Room {
    private enum CodingKeys: String, CodingKey {
        case id, createdAt, name, emoji, paletteIndex, showsBackgroundEmoji, showsSolidOverlay
    }

    /// A record without `showsBackgroundEmoji` keeps the emoji on its background; one without
    /// `showsSolidOverlay` has no overlay.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try container.decode(UUID.self, forKey: .id),
                  createdAt: try container.decode(Date.self, forKey: .createdAt),
                  name: try container.decode(String.self, forKey: .name),
                  emoji: try container.decode(String.self, forKey: .emoji),
                  paletteIndex: try container.decode(Int.self, forKey: .paletteIndex),
                  showsBackgroundEmoji: try container.decodeIfPresent(Bool.self, forKey: .showsBackgroundEmoji) ?? true,
                  showsSolidOverlay: try container.decodeIfPresent(Bool.self, forKey: .showsSolidOverlay) ?? false)
    }
}
