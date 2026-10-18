import XCTest
import Combine
@testable import HiveeConversation

final class ConversationTests: XCTestCase {
    @MainActor
    func testConnectedSendRequiresSenderAndOnlyClearsDraftOnSuccess() async {
        let chat = Conversation()
        chat.draft = "Hello"
        let beforeConnected = await chat.send()
        XCTAssertNil(beforeConnected)
        XCTAssertEqual(chat.draft, "Hello")
        XCTAssertTrue(chat.messages.isEmpty)

        chat.sendMessage = { _ in throw TestFailure.rejected }
        let failure = await chat.send()
        XCTAssertNil(failure)
        XCTAssertEqual(chat.draft, "Hello")
        XCTAssertTrue(chat.messages.isEmpty)
        XCTAssertNotNil(chat.sendError)
        XCTAssertFalse(chat.isSending)

        chat.sendError = nil
        chat.sendMessage = { ChatMessage(sender: .local, text: $0, engineItemID: 12) }
        let success = await chat.send()
        XCTAssertEqual(success?.text, "Hello")
        XCTAssertEqual(chat.messages.count, 1)
        XCTAssertEqual(chat.lastSentMessageID, success?.id)
        XCTAssertEqual(chat.draft, "")
    }

    func testHistoryMergeRetainsLiveMessagesAndDeduplicatesEngineItems() {
        let chat = Conversation()
        let first = ChatMessage(sender: .partner, text: "First", engineItemID: 1)
        let newest = ChatMessage(sender: .partner, text: "Second", engineItemID: 2)
        chat.receive(newest)
        chat.load([first, newest])
        chat.receive(newest)
        XCTAssertEqual(chat.messages, [first, newest])
    }

    @MainActor
    func testTypingOnlyNotifiesComposerObservers() async {
        let chat = connectedConversation()
        var historyUpdates = 0
        var composerUpdates = 0
        let historySubscription = chat.objectWillChange.sink { historyUpdates += 1 }
        let composerSubscription = chat.composer.objectWillChange.sink { composerUpdates += 1 }
        chat.draft = "H"
        chat.draft = "Hello"
        XCTAssertEqual(historyUpdates, 0)
        XCTAssertEqual(composerUpdates, 2)
        XCTAssertTrue(chat.composer.canSend)
        _ = await chat.send()
        XCTAssertGreaterThan(historyUpdates, 0)
        XCTAssertEqual(chat.composer.text, "")
        withExtendedLifetime((historySubscription, composerSubscription)) {}
    }

    @MainActor
    func testSendingPreservesMultilineTextAndRejectsEmptyDrafts() async {
        let chat = connectedConversation(messages: ChatMessage.fixtures)
        let original = chat.messages
        chat.draft = " \n\t "
        _ = await chat.send()
        XCTAssertEqual(chat.messages, original)
        XCTAssertNil(chat.lastSentMessageID)

        chat.draft = "  First line\nSecond line ❤️  "
        _ = await chat.send()
        XCTAssertEqual(chat.messages.dropLast(), original[...])
        XCTAssertEqual(chat.messages.last?.text, "First line\nSecond line ❤️")
        XCTAssertEqual(chat.messages.last?.sender, .local)
        XCTAssertEqual(chat.lastSentMessageID, chat.messages.last?.id)
        XCTAssertEqual(chat.draft, "")
        _ = await chat.send()
        XCTAssertEqual(chat.messages.count, original.count + 1)
    }

    @MainActor
    func testRapidSendsHaveDistinctIdentityAndConversationsStayIndependent() async {
        let first = connectedConversation()
        let second = connectedConversation()
        second.draft = "An unfinished draft"
        for index in 0..<100 {
            first.draft = "Message \(index)"
            _ = await first.send()
        }
        XCTAssertEqual(Set(first.messages.map(\.id)).count, 100)
        XCTAssertEqual(first.messages.map(\.text), (0..<100).map { "Message \($0)" })
        XCTAssertTrue(second.messages.isEmpty)
        XCTAssertEqual(second.draft, "An unfinished draft")
        XCTAssertEqual(Set(ChatMessage.fixtures.map(\.id)).count, ChatMessage.fixtures.count)
    }
    @MainActor
    func testDemoFactorySeedsOnlyWhenRequestedAndCanSend() async {
        let first = DemoConversationFactory.make(populated: true)
        let next = DemoConversationFactory.make(populated: false)
        XCTAssertEqual(first.messages, ChatMessage.fixtures)
        XCTAssertTrue(next.messages.isEmpty)
        next.draft = "Demo message"
        let sent = await next.send()
        XCTAssertEqual(sent?.text, "Demo message")
        XCTAssertEqual(next.messages.count, 1)
        XCTAssertEqual(first.messages, ChatMessage.fixtures)
    }

    func testHistoryAndEventsUseMessageTimestampThenID() {
        let chat = Conversation()
        let later = ChatMessage(sender: .partner, text: "Later", engineItemID: 1, timestamp: Date(timeIntervalSince1970: 20))
        let earlier = ChatMessage(sender: .local, text: "Earlier", engineItemID: 2, timestamp: Date(timeIntervalSince1970: 10))
        let tie = ChatMessage(sender: .local, text: "Tie", engineItemID: 3, timestamp: earlier.timestamp)
        chat.receive(later)
        chat.load([tie, earlier, later])
        XCTAssertEqual(chat.messages.map(\.text), ["Earlier", "Tie", "Later"])
        chat.receive(earlier)
        XCTAssertEqual(chat.messages.count, 3)
    }

    func testSavedHistoryAndDuplicateEventsDoNotBecomeLiveInsertions() {
        let saved = ChatMessage(sender: .partner, text: "Saved", engineItemID: 1)
        let chat = Conversation()
        chat.load([saved])
        XCTAssertTrue(chat.liveMessageIDs.isEmpty)
        chat.receive(saved)
        XCTAssertTrue(chat.liveMessageIDs.isEmpty)
        XCTAssertEqual(chat.messages, [saved])
    }

    func testHistoryMergeDoesNotAnimateSavedRowsAlongsideLiveArrivals() {
        let saved = ChatMessage(sender: .partner, text: "Saved", engineItemID: 1)
        let live = ChatMessage(sender: .partner, text: "Live", engineItemID: 2)
        let next = ChatMessage(sender: .partner, text: "Next", engineItemID: 3)
        let chat = Conversation()
        chat.receive(live)
        chat.load([saved, live])
        chat.receive(next)
        chat.load([saved, live, next])
        XCTAssertEqual(chat.liveMessageIDs, [next.id])
        XCTAssertEqual(Set(chat.messages.map(\.id)), [saved.id, live.id, next.id])
        chat.receive(next)
        XCTAssertEqual(chat.liveMessageIDs, [next.id])
    }

    func testInitiallyAvailableMessagesAreNotLiveInsertions() {
        let chat = Conversation(messages: ChatMessage.fixtures)
        XCTAssertTrue(chat.liveMessageIDs.isEmpty)
    }

    func testBatchPublishesOnceWithFinalOrderingAndNewestDuplicate() {
        let timestamp = Date(timeIntervalSince1970: 10)
        let saved = ChatMessage(sender: .partner, text: "Saved", engineItemID: 1, timestamp: timestamp)
        let live = ChatMessage(sender: .partner, text: "Live", engineItemID: 2, timestamp: timestamp)
        let updated = ChatMessage(id: live.id, sender: .partner, text: "Updated", engineItemID: 2, timestamp: timestamp)
        let chat = Conversation(messages: [saved])
        var snapshots: [[ChatMessage]] = []
        let subscription = chat.$messages.dropFirst().sink { snapshots.append($0) }

        chat.receive([live, saved, updated])

        XCTAssertEqual(snapshots, [[saved, updated]])
        XCTAssertEqual(chat.liveMessageIDs, [live.id])
        withExtendedLifetime(subscription) {}
    }

    func testEmptyAndIdenticalBatchesDoNotPublishOrBecomeLiveInsertions() {
        let saved = ChatMessage.fixtures[0]
        let chat = Conversation(messages: [saved])
        var updates = 0
        let subscription = chat.objectWillChange.sink { updates += 1 }
        chat.receive([])
        chat.receive([saved, saved])
        chat.receive(saved)
        XCTAssertEqual(updates, 0)
        XCTAssertTrue(chat.liveMessageIDs.isEmpty)
        withExtendedLifetime(subscription) {}
    }

    func testBatchUpdatesExistingMessageWithoutNewEntrance() {
        let saved = ChatMessage.fixtures[0]
        let update = ChatMessage(id: saved.id, sender: saved.sender, text: "Updated", engineItemID: saved.engineItemID,
                                 timestamp: saved.timestamp, storedAt: saved.storedAt)
        let chat = Conversation(messages: [saved])
        var updates = 0
        let subscription = chat.$messages.dropFirst().sink { _ in updates += 1 }
        chat.receive([update, update])
        XCTAssertEqual(chat.messages, [update])
        XCTAssertEqual(updates, 1)
        XCTAssertTrue(chat.liveMessageIDs.isEmpty)
        withExtendedLifetime(subscription) {}
    }

    func testEntranceTrackingRetainsOnlyLatestBatchAcrossRapidReceives() {
        let chat = Conversation()
        for index in 0..<100 {
            let first = ChatMessage(sender: .partner, text: "First \(index)", engineItemID: Int64(index * 2))
            let second = ChatMessage(sender: .partner, text: "Second \(index)", engineItemID: Int64(index * 2 + 1))
            chat.receive([first, second])
            XCTAssertEqual(chat.liveMessageIDs, [first.id, second.id])
            chat.receive(first)
            chat.load(chat.messages)
            XCTAssertEqual(chat.liveMessageIDs, [first.id, second.id])
        }
        XCTAssertEqual(chat.messages.count, 200)
        XCTAssertEqual(chat.liveMessageIDs.count, 2)
    }

    private func connectedConversation(messages: [ChatMessage] = []) -> Conversation {
        let conversation = Conversation(messages: messages)
        conversation.sendMessage = { ChatMessage(sender: .local, text: $0) }
        return conversation
    }
}

private enum TestFailure: Error { case rejected }
