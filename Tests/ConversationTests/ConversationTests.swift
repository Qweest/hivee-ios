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
        XCTAssertTrue(chat.canSend)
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

    private func connectedConversation(messages: [ChatMessage] = []) -> Conversation {
        let conversation = Conversation(messages: messages)
        conversation.sendMessage = { ChatMessage(sender: .local, text: $0) }
        return conversation
    }
}

private enum TestFailure: Error { case rejected }
