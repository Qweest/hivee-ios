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

/// Holds back photos, videos and files from the other person that arrive live, so the items of one
/// pick, which arrive as separate updates a few milliseconds apart, appear together as one stack
/// rather than one by one. Each item that joins restarts a short quiet period; when it passes with
/// nothing new, or a second after the first, everything held is let through at once. Anything else
/// arriving after them (text, a different kind, a message of the user's own) lets them through at
/// once, so the order stays right. Messages there when the room opens or loaded with history are
/// never held.
struct ArrivalHold: Equatable {
    /// How long after the last held item nothing new has to arrive.
    static let quiet: TimeInterval = 0.3
    /// The longest anything is held, from the first held item.
    static let longest: TimeInterval = 1

    /// Held messages, in the order they arrived.
    private(set) var held: [String] = []
    private var firstHeldMessage: ChatMessage?
    private var started: Date?
    private var lastArrival: Date?
    /// Messages already let through, so they are never held again.
    private var passed: Set<String> = []

    var isHolding: Bool { !held.isEmpty }

    /// When the held messages are let through, if nothing else lets them through first.
    var deadline: Date? {
        guard let started, let lastArrival else { return nil }
        return min(lastArrival.addingTimeInterval(Self.quiet), started.addingTimeInterval(Self.longest))
    }

    /// The messages to show now: `messages` without the ones held back. `isLive` is false while the
    /// room opens, when nothing is held.
    mutating func visible(_ messages: [ChatMessage], isLive: Bool, now: Date) -> [ChatMessage] {
        // Held messages deleted meanwhile are simply gone.
        let present = Set(messages.map(\.id))
        held.removeAll { !present.contains($0) }
        if held.isEmpty { reset() }
        for message in messages where !passed.contains(message.id) && !held.contains(message.id) {
            let holds = isLive && message.arrivedLive && !message.isOutgoing && MessageGroups.kind(of: message) != nil
            if holds, let first = firstHeldMessage, MessageGroups.joins(message, groupStartingWith: first) {
                held.append(message.id)
                lastArrival = now
            } else {
                // Anything else lets what is held through first, keeping the order.
                release()
                if holds {
                    held = [message.id]
                    firstHeldMessage = message
                    started = now
                    lastArrival = now
                } else {
                    passed.insert(message.id)
                }
            }
        }
        if let deadline, now >= deadline { release() }
        let holding = Set(held)
        return messages.filter { !holding.contains($0.id) }
    }

    /// Lets everything held through.
    mutating func release() {
        passed.formUnion(held)
        held = []
        reset()
    }

    private mutating func reset() {
        firstHeldMessage = nil
        started = nil
        lastArrival = nil
    }
}
