import Foundation

extension EmojiCatalog {
    /// A tab of the emoji picker: one or more of Unicode's groups under a name and a symbol, the way
    /// the emoji keyboard sorts them.
    struct Category: Identifiable, Sendable {
        let name: String
        /// An SF Symbol for the picker's category bar.
        let symbol: String
        let entries: [Entry]
        var id: String { name }
    }

    /// Every emoji, in the emoji keyboard's categories and order: smileys and people together, and
    /// activities before travel.
    static let categories: [Category] = {
        let byGroup = Dictionary(grouping: all, by: \.group)
        func category(_ name: String, _ symbol: String, _ groups: [String]) -> Category {
            Category(name: name, symbol: symbol, entries: groups.flatMap { byGroup[$0] ?? [] })
        }
        return [
            category("Smileys & People", "face.smiling", ["Smileys & Emotion", "People & Body"]),
            category("Animals & Nature", "leaf", ["Animals & Nature"]),
            category("Food & Drink", "fork.knife", ["Food & Drink"]),
            category("Activities", "basketball", ["Activities"]),
            category("Travel & Places", "car", ["Travel & Places"]),
            category("Objects", "lightbulb", ["Objects"]),
            category("Symbols", "heart", ["Symbols"]),
            category("Flags", "flag", ["Flags"]),
        ]
    }()

    /// The category an emoji is in, if the catalog has it.
    static func category(of emoji: String) -> Category? {
        categories.first { $0.entries.contains { $0.emoji == emoji } }
    }
}
