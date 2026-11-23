import Foundation

/// Curated local vocabulary; no network request is needed to name a room.
enum RoomNameGenerator {
    static let adjectives = [
        "Purple", "Quiet", "Misty", "Golden", "Hidden", "Sleepy", "Cosmic", "Wild",
        "Moonlit", "Mossy", "Frozen", "Sunny", "Stormy", "Silver", "Amber", "Emerald",
        "Crimson", "Indigo", "Scarlet", "Violet", "Coral", "Azure", "Copper", "Jade",
        "Neon", "Chrome", "Glitched", "Synthetic", "Electric", "Digital", "Quantum", "Pixelated",
        "Holographic", "Cyber", "Binary", "Analog", "Encrypted", "Anonymous", "Rogue", "Rootless",
        "Shadowy", "Secret", "Wireless", "Offline", "Recursive", "Unlisted", "Ghostly", "Forbidden",
        "Velvet", "Sultry", "Wicked", "Smoky", "Midnight", "Silken", "Magnetic", "Intimate",
        "Restless", "Untamed", "Lavish", "Afterhours", "Crooked", "Tiny", "Sticky", "Suspicious",
        "Wobbly", "Awkward", "Lazy", "Grumpy", "Curious", "Lucky", "Lost", "Strange",
        "Royal", "Haunted", "Infinite", "Phantom", "Ancient", "Floating", "Dreamy", "Celestial",
        "Lunar", "Solar", "Astral", "Radiant", "Hollow", "Forgotten", "Impossible", "Enchanted",
        "Rusty", "Dusty", "Cozy", "Warm", "Chilly", "Breezy", "Salty", "Sweet",
        "Bitter", "Spicy", "Feral", "Reckless", "Daring", "Silent", "Echoing", "Distant"
    ]

    /// Places, the second word of every name.
    static let places = [
        "Forest", "Meadow", "Harbor", "Valley", "Garden", "Island", "Lagoon", "Canyon",
        "Orchard", "Grove", "Glacier", "Desert", "Oasis", "Waterfall", "Marsh", "Reef",
        "Beach", "Mountain", "Prairie", "Tundra", "Mainframe", "Rooftop", "Terminal", "Megacity",
        "Arcade", "Grid", "Circuit", "Datacenter", "Satellite", "Spaceport", "Reactor", "Lab",
        "Proxy", "Shell", "Sandbox", "Server", "Backdoor", "Firewall", "Cache", "Network",
        "Vault", "Console", "Portal", "Gateway", "Lounge", "Motel", "Bedroom", "Speakeasy",
        "Penthouse", "Nightclub", "Cabaret", "Bar", "Terrace", "Balcony", "Boudoir", "Hideaway",
        "Table", "Kitchen", "Elevator", "Laundromat", "Couch", "Pantry", "Closet", "Attic",
        "Basement", "Garage", "Hallway", "Staircase", "Bathtub", "Fridge", "Bookshelf", "Doorway",
        "Palace", "White House", "Cathedral", "Observatory", "Void", "Castle", "Citadel", "Temple",
        "Library", "Museum", "Theater", "Planetarium", "Station", "Subway", "Airport", "Diner",
        "Bodega", "Bakery", "Workshop", "Studio", "Carnival", "Circus", "Labyrinth", "Bunker",
        "Outpost", "Lighthouse", "Windmill", "Greenhouse", "Treehouse", "Cabin", "Courtyard", "Bridge"
    ]

    static var combinationCount: Int { adjectives.count * places.count }

    /// The name in a given slot of every adjective-and-place combination, adjectives first.
    static func name(at index: Int) -> String {
        let slot = index % combinationCount
        return "\(adjectives[slot % adjectives.count]) \(places[slot / adjectives.count])"
    }

    static func random(excluding existing: Set<String> = []) -> String {
        // Random starting point, then a bounded scan guarantees an unused name if one exists.
        let start = Int.random(in: 0..<combinationCount)
        for offset in 0..<combinationCount {
            let name = name(at: (start + offset) % combinationCount)
            if !existing.contains(name) { return name }
        }
        // Names are display labels, never identity; allow reuse if the vocabulary is exhausted.
        return name(at: start)
    }
}
