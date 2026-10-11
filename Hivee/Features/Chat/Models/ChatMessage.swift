import Foundation

struct ChatMessage: Identifiable, Equatable {
    enum Sender: Equatable {
        case local
        case partner
    }

    let id: UUID
    let sender: Sender
    let text: String
    let engineItemID: Int64?

    init(id: UUID = UUID(), sender: Sender, text: String, engineItemID: Int64? = nil) {
        self.id = id
        self.sender = sender
        self.text = text
        self.engineItemID = engineItemID
    }
}
