import Foundation

/// Every emoji, grouped and named as Unicode does (the data is generated into `EmojiCatalog.swift`
/// by `scripts/generate-emoji-catalog.py`), and the friendlier part of it that new rooms are
/// given at random. A room's own settings take any emoji.
enum EmojiCatalog {
    struct Group {
        let name: String
        let subgroups: [Subgroup]
    }

    struct Subgroup {
        let name: String
        /// One emoji per line: the emoji, a tab, and its name.
        let list: String
    }

    struct Entry: Hashable, Sendable {
        let emoji: String
        let name: String
        let group: String
        let subgroup: String
    }

    /// Every emoji, in Unicode's order.
    static let all: [Entry] = groups.flatMap { group in
        group.subgroups.flatMap { subgroup in
            subgroup.list.split(separator: "\n").map { line in
                let parts = line.split(separator: "\t", maxSplits: 1)
                return Entry(emoji: String(parts[0]), name: parts.count > 1 ? String(parts[1]) : "",
                             group: group.name, subgroup: subgroup.name)
            }
        }
    }

    // MARK: New rooms

    /// What a new room's emoji is picked from: animals and plants, food, places and transport,
    /// activities and objects, and a few cheerful faces, hearts and hands. Left out are faces and
    /// people in general (half of them are moods a room should not start with, and people come with
    /// a skin tone, gender or job the app should not pick for someone), symbols, flags, and the
    /// odd emoji that would be an unpleasant surprise.
    static let forNewRooms: [String] = all.filter { entry in
        if friendly.contains(entry.emoji) { return true }
        return newRoomGroups.contains(entry.group) && !excludedSubgroups.contains(entry.subgroup)
            && !excludedNames.contains(entry.name) && !entry.isClockFace
    }.map(\.emoji)

    static let newRoomGroups: Set<String> = ["Animals & Nature", "Food & Drink", "Travel & Places", "Activities", "Objects"]

    static let excludedSubgroups: Set<String> = ["place-religious", "medical"]

    /// Unicode names, so a typo shows in the tests rather than letting an emoji through.
    static let excludedNames: Set<String> = [
        // Weapons and danger
        "water pistol", "bomb", "dagger", "crossed swords", "kitchen knife", "axe", "bow and arrow",
        "boomerang", "chains", "military helmet", "firecracker",
        // Death, illness and pests
        "coffin", "funeral urn", "headstone", "cigarette", "microbe", "cockroach", "mosquito", "fly",
        "worm", "wilted flower", "petri dish", "test tube", "dna", "x-ray", "crutch",
        // Bathroom and the like
        "toilet", "plunger", "razor", "mouse trap", "roll of paper", "wastebasket",
        // Gloomy or merely functional
        "derelict house", "oil drum", "low battery", "muted speaker", "bell with slash",
        "chart decreasing", "broken chain",
        // Double meanings
        "eggplant",
    ]

    /// The few faces, hearts and hands new rooms may get, in their default (yellow) look.
    static let friendly: Set<String> = [
        "😀", "😃", "😄", "😁", "😆", "😊", "😇", "🙂", "😉", "😍", "🥰", "😘", "😋", "😎", "🤩",
        "🥳", "🤠", "🤗", "🤓", "😺", "😸", "😻", "👻", "👽", "🤖", "👾",
        "❤️", "🧡", "💛", "💚", "💙", "🩵", "💜", "🤎", "🖤", "🩶", "🤍", "🩷", "💖", "💗", "💓",
        "💞", "💕", "💝",
        "👋", "✌️", "🤙", "👍", "🙌", "👏", "🫶", "🤞",
    ]
}

private extension EmojiCatalog.Entry {
    /// One of the 24 clock faces (“one o’clock”, “one-thirty” …): symbols more than things, and so
    /// many of them that they would crowd out the rest.
    var isClockFace: Bool {
        subgroup == "time" && (name.hasSuffix("o’clock") || name.hasSuffix("-thirty"))
    }
}
