import XCTest
@testable import HiveeConversation

final class MessageScrollUpdateTests: XCTestCase {
    func testLoadedOrReceivedBatchOnlyFollowsWhenNearBottom() {
        let existing = UUID()
        let first = MessageScrollUpdate(messageIDs: [existing], lastSentMessageID: nil)
        let batch = MessageScrollUpdate(messageIDs: [existing, UUID(), UUID()], lastSentMessageID: nil)
        XCTAssertTrue(batch.shouldScroll(after: first, nearBottom: true))
        XCTAssertFalse(batch.shouldScroll(after: first, nearBottom: false))
    }

    func testOwnSendAlwaysScrollsEvenWhenItsEventWasAlreadyReceived() {
        let sentID = UUID()
        let beforeEvent = MessageScrollUpdate(messageIDs: [], lastSentMessageID: nil)
        let event = MessageScrollUpdate(messageIDs: [sentID], lastSentMessageID: nil)
        let sent = MessageScrollUpdate(messageIDs: [sentID], lastSentMessageID: sentID)
        XCTAssertTrue(sent.shouldScroll(after: beforeEvent, nearBottom: false))
        XCTAssertTrue(sent.shouldScroll(after: event, nearBottom: false))
        XCTAssertTrue(sent.shouldScroll(after: beforeEvent, nearBottom: true))
    }

    func testDuplicateReorderAndRemovalDoNotRequestScroll() {
        let a = UUID(), b = UUID()
        let previous = MessageScrollUpdate(messageIDs: [a, b], lastSentMessageID: a)
        XCTAssertFalse(previous.shouldScroll(after: previous, nearBottom: true))
        XCTAssertFalse(MessageScrollUpdate(messageIDs: [b, a], lastSentMessageID: a)
            .shouldScroll(after: previous, nearBottom: true))
        XCTAssertFalse(MessageScrollUpdate(messageIDs: [a], lastSentMessageID: a)
            .shouldScroll(after: previous, nearBottom: true))
    }
}
