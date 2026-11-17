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

    /// The picker's grid: five rows filled column by column with every category in turn, each
    /// filled out to whole columns with empty places and followed by one blank column. Every column
    /// is alike, so where anything sits is plain arithmetic: a lazy grid that only builds the
    /// columns on screen estimates the rest exactly, and a jump to a computed offset lands there.
    static let pickerGrid = PickerGrid(categories: categories, rows: 5)

    struct PickerGrid: Sendable {
        let rows: Int
        /// Column by column, top to bottom: an emoji, or nil for an empty place.
        let slots: [Entry?]
        /// The column each category starts at, in the order of `categories`.
        let startColumns: [Int]
        private let columns: [String: Int]

        init(categories: [Category], rows: Int) {
            var slots: [Entry?] = []
            var starts: [Int] = []
            var columns: [String: Int] = [:]
            for category in categories {
                starts.append(slots.count / rows)
                for entry in category.entries {
                    columns[entry.emoji] = slots.count / rows
                    slots.append(entry)
                }
                let filled = (slots.count + rows - 1) / rows * rows + rows
                slots += Array(repeating: nil, count: filled - slots.count)
            }
            self.rows = rows
            self.slots = slots
            self.startColumns = starts
            self.columns = columns
        }

        var columnCount: Int { slots.count / rows }

        /// The column an emoji is in, or nil when the catalog does not have it.
        func column(of emoji: String) -> Int? { columns[emoji] }

        /// The category whose columns include this one: the last that starts at or before it.
        func category(atColumn column: Int) -> Int {
            startColumns.lastIndex { $0 <= column } ?? 0
        }
    }
}
