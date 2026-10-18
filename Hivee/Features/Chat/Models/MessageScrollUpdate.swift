import Foundation

/// One scroll decision for a message update, including a successful send.
struct MessageScrollUpdate: Equatable {
    let messageIDs: [UUID]
    let lastSentMessageID: UUID?

    func shouldScroll(after previous: Self, nearBottom: Bool) -> Bool {
        if let lastSentMessageID, lastSentMessageID != previous.lastSentMessageID { return true }
        guard nearBottom else { return false }
        let existing = Set(previous.messageIDs)
        return messageIDs.contains { !existing.contains($0) }
    }
}
