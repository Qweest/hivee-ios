import Foundation

struct Room: Identifiable, Hashable, Codable {
    let id: UUID
    let createdAt: Date
    let name: String
    let emoji: String
    /// The room's color, as a place in the app's palette of `paletteCount` colors.
    let paletteIndex: Int
    static let paletteCount = 12
    /// How the room's chat background looks.
    let background: Background

    /// The room's chat background: its color with its emoji scattered over it, its color alone,
    /// or the emoji picture under a black or white layer that fades in from clear at the top.
    enum Background: String, Codable, CaseIterable {
        case emoji, color, overlay

        var showsEmoji: Bool { self != .color }
        var showsOverlay: Bool { self == .overlay }
    }

    /// The longest name a room can be given.
    static let maxNameLength = 40

    init(id: UUID, createdAt: Date, name: String, emoji: String, paletteIndex: Int,
         background: Background = .emoji) {
        self.id = id
        self.createdAt = createdAt
        self.name = name
        self.emoji = emoji
        self.paletteIndex = paletteIndex
        self.background = background
    }

    /// The same room with a new name, emoji, color or background.
    func edited(name: String? = nil, emoji: String? = nil, paletteIndex: Int? = nil,
                background: Background? = nil) -> Room {
        Room(id: id, createdAt: createdAt, name: name ?? self.name, emoji: emoji ?? self.emoji,
             paletteIndex: paletteIndex ?? self.paletteIndex,
             background: background ?? self.background)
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
        case id, createdAt, name, emoji, paletteIndex, background
    }

    /// A record without a background it knows, missing or unrecognized, shows the emoji; the rest
    /// of the room still loads.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(id: try container.decode(UUID.self, forKey: .id),
                  createdAt: try container.decode(Date.self, forKey: .createdAt),
                  name: try container.decode(String.self, forKey: .name),
                  emoji: try container.decode(String.self, forKey: .emoji),
                  paletteIndex: try container.decode(Int.self, forKey: .paletteIndex),
                  background: (try? container.decodeIfPresent(Background.self, forKey: .background)) ?? .emoji)
    }
}
