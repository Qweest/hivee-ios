import Foundation

/// Photos, videos or files sent together in one pick show as one stack. The engine has no notion of
/// a pick, so it is worked out from timing: back-to-back messages from one sender, of one kind
/// (photos and videos together, or files), sent at most a second after the first of them. One pick's
/// items share a send time: exact on the sender's device, rounded down to the second on the other
/// person's, so a pick that straddles a second boundary differs by one second there. Text and voice
/// messages never group.
enum MessageGroups {
    /// The most a later item's send time can differ from the first's.
    static let window: TimeInterval = 1

    enum Kind: Equatable { case media, file }

    static func kind(of message: ChatMessage) -> Kind? {
        guard let file = message.file, file.voice == nil else { return nil }
        return file.media != nil ? .media : .file
    }

    /// Whether `message` belongs with a group that starts with `first`.
    static func joins(_ message: ChatMessage, groupStartingWith first: ChatMessage) -> Bool {
        guard let kind = kind(of: message) else { return false }
        return message.isOutgoing == first.isOutgoing && kind == self.kind(of: first)
            && abs(message.date.timeIntervalSince(first.date)) <= window
    }

    /// The messages in order, each group of one or more together.
    static func group(_ messages: [ChatMessage]) -> [[ChatMessage]] {
        var groups: [[ChatMessage]] = []
        for message in messages {
            if let first = groups.last?.first, joins(message, groupStartingWith: first) {
                groups[groups.count - 1].append(message)
            } else {
                groups.append([message])
            }
        }
        return groups
    }

    /// The messages in order, with each stack's items as its spread-out strip shows them from left
    /// to right: the other person's in order, and the user's own reversed, since their strip runs
    /// from the right-hand edge to the left.
    static func leftToRight(_ messages: [ChatMessage]) -> [ChatMessage] {
        group(messages).flatMap { $0.first?.isOutgoing == true ? Array($0.reversed()) : $0 }
    }
}
