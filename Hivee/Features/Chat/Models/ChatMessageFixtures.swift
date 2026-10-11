import Foundation

/// Deterministic sample data for the temporary demo and previews.
extension ChatMessage {
    static let fixtures: [ChatMessage] = [
        ChatMessage(id: fixtureID(1), sender: .partner, text: "Hey, found our little corner of the world 🌿", timestamp: Date(timeIntervalSince1970: 1735689660)),
        ChatMessage(id: fixtureID(2), sender: .local, text: "I like it here", timestamp: Date(timeIntervalSince1970: 1735689720)),
        ChatMessage(id: fixtureID(3), sender: .local, text: "How was your day?", timestamp: Date(timeIntervalSince1970: 1735689780)),
        ChatMessage(id: fixtureID(4), sender: .partner, text: "Pretty good! Took the long way home and found a tiny café I'd never noticed before.", timestamp: Date(timeIntervalSince1970: 1735689840)),
        ChatMessage(id: fixtureID(5), sender: .partner, text: "We should go together sometime ☕️", timestamp: Date(timeIntervalSince1970: 1735689900)),
        ChatMessage(id: fixtureID(6), sender: .local, text: "Yes please. Saturday?", timestamp: Date(timeIntervalSince1970: 1735689960)),
        ChatMessage(id: fixtureID(7), sender: .partner, text: "Perfect.\nCoffee first, then a walk with absolutely no plan.", timestamp: Date(timeIntervalSince1970: 1735690020)),
        ChatMessage(id: fixtureID(8), sender: .local, text: "My kind of plan ❤️", timestamp: Date(timeIntervalSince1970: 1735690080))
    ]

    private static func fixtureID(_ value: Int) -> UUID {
        UUID(uuidString: String(format: "10000000-0000-0000-0000-%012d", value))!
    }
}
