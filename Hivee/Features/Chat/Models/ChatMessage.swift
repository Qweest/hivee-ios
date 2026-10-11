import Foundation

nonisolated struct ChatMessage: Identifiable, Equatable {
    enum Sender: Equatable {
        case local
        case partner
    }

    let id: UUID
    let sender: Sender
    let text: String
    let engineItemID: Int64?
    let timestamp: Date
    let storedAt: Date

    init(id: UUID = UUID(), sender: Sender, text: String, engineItemID: Int64? = nil, timestamp: Date = Date(), storedAt: Date? = nil) {
        self.id = id
        self.sender = sender
        self.text = text
        self.engineItemID = engineItemID
        self.timestamp = timestamp
        self.storedAt = storedAt ?? timestamp
    }
}
