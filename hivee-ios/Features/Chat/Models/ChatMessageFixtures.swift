import Foundation

/// Deterministic sample data for the temporary demo and previews.
extension ChatMessage {
    static let fixtures: [ChatMessage] = [
        ChatMessage(id: fixtureID(1), sender: .partner, text: "Hey, found our little corner of the world 🌿"),
        ChatMessage(id: fixtureID(2), sender: .local, text: "I like it here"),
        ChatMessage(id: fixtureID(3), sender: .local, text: "How was your day?"),
        ChatMessage(id: fixtureID(4), sender: .partner, text: "Pretty good! Took the long way home and found a tiny café I'd never noticed before."),
        ChatMessage(id: fixtureID(5), sender: .partner, text: "We should go together sometime ☕️"),
        ChatMessage(id: fixtureID(6), sender: .local, text: "Yes please. Saturday?"),
        ChatMessage(id: fixtureID(7), sender: .partner, text: "Perfect.\nCoffee first, then a walk with absolutely no plan."),
        ChatMessage(id: fixtureID(8), sender: .local, text: "My kind of plan ❤️")
    ]

    private static func fixtureID(_ value: Int) -> UUID {
        UUID(uuidString: String(format: "10000000-0000-0000-0000-%012d", value))!
    }
}
