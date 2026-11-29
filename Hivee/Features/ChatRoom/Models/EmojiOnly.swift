import Foundation

/// Whether a text message is only a few emoji, which its bubble shows at a bigger size, the way
/// the system's messaging apps do.
enum EmojiOnly {
    /// The most emoji a message can have and still be shown big.
    static let maxCount = 3

    /// How many emoji the text is, from 1 to `maxCount`, or nil when it has anything else (letters,
    /// digits, punctuation) or more emoji than that. Spaces between them are allowed.
    static func count(in text: String) -> Int? {
        var count = 0
        for character in text where !character.isWhitespace {
            guard character.isEmoji else { return nil }
            count += 1
            if count > maxCount { return nil }
        }
        return count == 0 ? nil : count
    }
}

private extension Character {
    /// Drawn as an emoji. Digits, `#`, `*` and symbols like “©” or “❤” have the emoji property
    /// too but are text on their own; they count only with what follows them in the same
    /// character, such as the variation selector of “❤️” or the keycap of “1️⃣”.
    var isEmoji: Bool {
        guard let first = unicodeScalars.first else { return false }
        return first.properties.isEmojiPresentation
            || (first.properties.isEmoji && unicodeScalars.count > 1)
    }
}
