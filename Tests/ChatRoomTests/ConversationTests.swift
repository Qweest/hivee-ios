import XCTest
@testable import ChatRoomCore

final class ConversationTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_000)

    private func stored(_ id: Int64, outgoing: Bool = false, at seconds: Double = 0, failed: Bool = false) -> ChatMessage {
        .stored(itemID: id, isOutgoing: outgoing, text: "m\(id)", date: t0.addingTimeInterval(seconds), isFailed: failed)
    }

    func testSendKeepsItsPlaceAndIdentityOnceStored() {
        var conversation = Conversation(messages: [stored(1)])
        let local = ChatMessage.local(text: "hi", date: t0.addingTimeInterval(5))
        conversation.append(local)
        conversation.resolve(local.id, with: stored(2, outgoing: true, at: 5))
        XCTAssertEqual(conversation.messages.map(\.id), ["item-1", local.id])
        XCTAssertEqual(conversation.messages.last?.itemID, 2)
    }

    func testResolveDropsACopyThatArrivedFirst() {
        let local = ChatMessage.local(text: "hi")
        var conversation = Conversation(messages: [local])
        conversation.apply([stored(2, outgoing: true)])
        conversation.resolve(local.id, with: stored(2, outgoing: true))
        XCTAssertEqual(conversation.messages.map(\.id), [local.id])
    }

    func testUpdatesChangeKnownMessagesInPlaceAndAppendNewOnes() {
        var conversation = Conversation(messages: [stored(1, outgoing: true), stored(2)])
        conversation.apply([stored(1, outgoing: true, failed: true), stored(3)])
        XCTAssertEqual(conversation.messages.map(\.itemID), [1, 2, 3])
        XCTAssertTrue(conversation.messages[0].isFailed)
        conversation.apply([stored(3)])
        XCTAssertEqual(conversation.messages.count, 3)
    }

    func testLoadKeepsIdentitiesAndMessagesNotYetInHistory() {
        let local = ChatMessage.local(text: "sending", date: t0.addingTimeInterval(9))
        let sentEarlier = ChatMessage.local(text: "sent", date: t0.addingTimeInterval(1))
        var conversation = Conversation(messages: [sentEarlier, local])
        conversation.resolve(sentEarlier.id, with: stored(1, outgoing: true, at: 1))
        // A message stored while the history was loading is newer than it, and stays.
        conversation.apply([stored(5, at: 10)])
        conversation.load([stored(1, outgoing: true, at: 1), stored(2, at: 2)])
        XCTAssertEqual(conversation.messages.map(\.id), [sentEarlier.id, "item-2", local.id, "item-5"])
    }

    func testLoadDropsStoredMessagesGoneFromHistory() {
        var conversation = Conversation(messages: [stored(1), stored(2, at: 2)])
        conversation.load([stored(2, at: 2)])
        XCTAssertEqual(conversation.messages.map(\.itemID), [2])
    }

    func testFailureAndUndoableRemoval() {
        let local = ChatMessage.local(text: "hi")
        var conversation = Conversation(messages: [stored(1), local, stored(2)])
        conversation.markFailed(local.id)
        XCTAssertTrue(conversation.messages[1].isFailed)
        let removed = conversation.remove(local.id)
        XCTAssertEqual(removed?.index, 1)
        XCTAssertEqual(conversation.messages.map(\.itemID), [1, 2])
        conversation.restore(removed!.message, at: removed!.index)
        conversation.restore(removed!.message, at: removed!.index)
        XCTAssertEqual(conversation.messages.map(\.id), ["item-1", local.id, "item-2"])
        XCTAssertNil(conversation.remove("missing"))
    }

    func testOnlySendsAndLiveMessagesCountAsNew() {
        var conversation = Conversation()
        conversation.load([stored(1), stored(2, at: 2)])
        XCTAssertEqual(conversation.newMessageCount, 0)
        conversation.load([stored(1), stored(2, at: 2), stored(3, at: 3)])
        XCTAssertEqual(conversation.newMessageCount, 0, "a reload that adds messages is not new")
        conversation.apply([stored(4, at: 4)])
        conversation.apply([stored(4, at: 4, failed: true)])
        XCTAssertEqual(conversation.newMessageCount, 1, "a live message counts once; its updates do not")
        conversation.append(.local(text: "hi"))
        XCTAssertEqual(conversation.newMessageCount, 2)
    }

    private func unread(_ id: Int64, at seconds: Double = 0, outgoing: Bool = false) -> ChatMessage {
        .stored(itemID: id, isOutgoing: outgoing, text: "m\(id)", date: t0.addingTimeInterval(seconds), isUnread: true)
    }

    func testUnreadMessagesAReloadCatchesUpOnCountAsNew() {
        var conversation = Conversation()
        XCTAssertFalse(conversation.hasLoaded)
        conversation.load([stored(1), unread(2, at: 2)])
        XCTAssertTrue(conversation.hasLoaded)
        XCTAssertEqual(conversation.newMessageCount, 0, "what a room opens with is never new")
        // Back from the background: one unread message from the other person arrived meanwhile,
        // plus one of ours sent from another device and an old unread one the history now reaches.
        conversation.load([unread(0, at: -5), stored(1), unread(2, at: 2), unread(3, at: 3), unread(4, at: 4, outgoing: true)])
        XCTAssertEqual(conversation.newMessageCount, 1)
        XCTAssertEqual(conversation.messages.map(\.itemID), [0, 1, 2, 3, 4])
        XCTAssertEqual(conversation.messages.map(\.isUnread), [true, false, true, true, true], "each keeps the engine's status")
        conversation.load([stored(1), unread(2, at: 2), unread(3, at: 3)])
        XCTAssertEqual(conversation.newMessageCount, 1, "a message counts once")
    }

    func testAMessageStaysUnreadThroughUpdatesUntilItIsSeen() {
        var conversation = Conversation()
        conversation.load([stored(1)])
        // A photo arrives, and the reply to its download request updates it before it is seen.
        conversation.apply([unread(2, at: 2)])
        conversation.apply([unread(2, at: 2)])
        XCTAssertEqual(conversation.messages.map(\.isUnread), [false, true])
        XCTAssertEqual(conversation.newMessageCount, 1)
    }

    func testASeenMessageStaysReadWhateverArrivesLater() {
        var conversation = Conversation()
        conversation.load([stored(1), unread(2, at: 2), unread(3, at: 3)])
        XCTAssertEqual(conversation.markRead([2, 9]), [2], "only what was unread here")
        XCTAssertEqual(conversation.markRead([2]), [], "seen twice counts once")
        XCTAssertEqual(conversation.unconfirmedReads, [2])
        // An update made before the read reached the engine still says unread.
        conversation.apply([unread(2, at: 2)])
        XCTAssertEqual(conversation.messages.map(\.isUnread), [false, false, true])
        XCTAssertEqual(conversation.unconfirmedReads, [2])
    }

    func testReadsAreKeptUntilTheEngineHasThem() {
        var conversation = Conversation()
        conversation.load([unread(1), unread(2, at: 2), unread(3, at: 3)])
        conversation.markRead([1, 2, 3])
        conversation.confirmRead([1])
        XCTAssertEqual(conversation.unconfirmedReads, [2, 3])
        // The engine took one more; the third is still unread there and has to be sent again.
        conversation.load([stored(1), stored(2, at: 2), unread(3, at: 3)])
        XCTAssertEqual(conversation.unconfirmedReads, [3])
        XCTAssertEqual(conversation.messages.map(\.isUnread), [false, false, false])
        // Its message deleted elsewhere: nothing left to send.
        conversation.removeDeleted([3])
        XCTAssertTrue(conversation.unconfirmedReads.isEmpty)
    }

    func testAReadOfAMessageNewerThanTheHistoryIsKept() {
        var conversation = Conversation()
        conversation.load([stored(1)])
        // Arrived and seen while a history asked for earlier was still on its way.
        conversation.apply([unread(2, at: 2)])
        conversation.markRead([2])
        conversation.load([stored(1)])
        XCTAssertEqual(conversation.messages.map(\.itemID), [1, 2])
        XCTAssertEqual(conversation.unconfirmedReads, [2])
    }

    func testAReadTheEngineNeverGotIsFoundAgainOnTheNextLoad() {
        var conversation = Conversation()
        conversation.load([unread(1)])
        conversation.markRead([1])
        conversation.confirmRead([1])
        // Confirmed, yet the engine still lists it unread: it is sent again rather than shown as new.
        conversation.load([unread(1)])
        XCTAssertEqual(conversation.messages.map(\.isUnread), [false])
        XCTAssertEqual(conversation.unconfirmedReads, [1])
    }

    func testDeletedAndClearedMessagesNeedNoRead() {
        var conversation = Conversation()
        conversation.load([unread(1), unread(2, at: 2), unread(3, at: 3)])
        conversation.markRead([1, 2, 3])
        conversation.remove("item-1")
        XCTAssertEqual(conversation.unconfirmedReads, [2, 3])
        _ = conversation.removeAll()
        XCTAssertTrue(conversation.unconfirmedReads.isEmpty)
    }

    func testDeletedMessageStaysGoneUntilTheEngineAnswers() throws {
        var conversation = Conversation(messages: [stored(1), stored(2, at: 2)])
        let removed = try XCTUnwrap(conversation.remove("item-2"))
        // A reload or an update arriving before the engine confirms still has the message.
        conversation.load([stored(1), stored(2, at: 2)])
        conversation.apply([stored(2, at: 2)])
        XCTAssertEqual(conversation.messages.map(\.itemID), [1])
        // Refused: it comes back in its place.
        conversation.restore(removed.message, at: removed.index)
        XCTAssertEqual(conversation.messages.map(\.itemID), [1, 2])
        XCTAssertTrue(conversation.deletingItemIDs.isEmpty)
        // Confirmed: later history without it changes nothing, and the set is clear.
        conversation.remove("item-2")
        conversation.finishDeleting(2)
        conversation.load([stored(1)])
        XCTAssertEqual(conversation.messages.map(\.itemID), [1])
        XCTAssertTrue(conversation.deletingItemIDs.isEmpty)
    }

    func testClearedMessagesStayGoneUntilTheEngineAnswers() {
        var conversation = Conversation(messages: [stored(1), stored(2, at: 1)])
        let removed = conversation.removeAll()
        XCTAssertTrue(conversation.messages.isEmpty)
        conversation.load([stored(1), stored(2, at: 1)])
        conversation.apply([stored(2, at: 1), stored(3, at: 2)])
        XCTAssertEqual(conversation.messages.compactMap(\.itemID), [3])
        conversation.restore(removed)
        XCTAssertEqual(conversation.messages.compactMap(\.itemID), [1, 2, 3])
        let again = conversation.removeAll()
        conversation.finishDeleting(again)
        conversation.apply([stored(4, at: 3)])
        XCTAssertEqual(conversation.messages.compactMap(\.itemID), [4])
    }

    func testVoiceMessagesDownloadOnTheirOwnUpToTheirLimit() {
        func voice(size: Int64, state: FileAttachment.State = .offered) -> FileAttachment {
            FileAttachment(fileID: 1, name: "voice.m4a", size: size, state: state, voice: .init(duration: 30))
        }
        XCTAssertTrue(voice(size: FileAttachment.Voice.autoDownloadLimit).downloadsOnItsOwn)
        XCTAssertFalse(voice(size: FileAttachment.Voice.autoDownloadLimit + 1).downloadsOnItsOwn)
        // Only while it waits to be downloaded.
        XCTAssertFalse(voice(size: 48_000, state: .downloading).downloadsOnItsOwn)
        XCTAssertFalse(voice(size: 48_000, state: .ready).downloadsOnItsOwn)
        // A plain file of the same size waits for a tap.
        XCTAssertFalse(FileAttachment(fileID: 2, name: "a.m4a", size: 48_000, state: .offered).downloadsOnItsOwn)
    }

    func testSeenMessagesStopCountingAsUnread() {
        var conversation = Conversation()
        conversation.load([.stored(itemID: 1, isOutgoing: false, text: "Older", date: .now, isUnread: true),
                           .stored(itemID: 2, isOutgoing: false, text: "Newer", date: .now, isUnread: true)])
        conversation.markRead([1])
        XCTAssertEqual(conversation.messages.map(\.isUnread), [false, true])
        // A fresh load takes the engine's status again.
        conversation.load([.stored(itemID: 1, isOutgoing: false, text: "Older", date: .now),
                           .stored(itemID: 2, isOutgoing: false, text: "Newer", date: .now, isUnread: true)])
        XCTAssertEqual(conversation.messages.map(\.isUnread), [false, true])
        // A history asked for before the read reached the engine still lists it unread; it stays read.
        conversation.load([.stored(itemID: 1, isOutgoing: false, text: "Older", date: .now, isUnread: true),
                           .stored(itemID: 2, isOutgoing: false, text: "Newer", date: .now, isUnread: true)])
        XCTAssertEqual(conversation.messages.map(\.isUnread), [false, true])
    }

    func testDeletingAMessageWhileItSendsDeletesItOnceStored() {
        var conversation = Conversation(messages: [stored(1)])
        let local = ChatMessage.local(text: "oops", date: t0.addingTimeInterval(5))
        conversation.append(local)
        conversation.remove(local.id)
        conversation.resolve(local.id, with: stored(2, outgoing: true, at: 5))
        XCTAssertEqual(conversation.messages.map(\.itemID), [1], "the stored copy doesn't come back")
        XCTAssertEqual(conversation.takeCancelledItemIDs(), [2])
        XCTAssertEqual(conversation.takeCancelledItemIDs(), [], "each is handed over once")
        conversation.apply([stored(2, outgoing: true, at: 5)])
        conversation.load([stored(1), stored(2, outgoing: true, at: 5)])
        XCTAssertEqual(conversation.messages.map(\.itemID), [1], "updates and reloads leave it out until the engine deletes it")
        conversation.finishDeleting(2)
        // A send that failed instead just goes.
        let failing = ChatMessage.local(text: "x")
        conversation.append(failing)
        conversation.remove(failing.id)
        conversation.markFailed(failing.id)
        XCTAssertEqual(conversation.takeCancelledItemIDs(), [])
    }

    func testMessagesDeletedElsewhereLeave() {
        var conversation = Conversation()
        conversation.load([stored(1), stored(2, at: 2)])
        conversation.removeDeleted([2])
        XCTAssertEqual(conversation.messages.map(\.itemID), [1])
        // A reload whose history still lists a deleted newest message doesn't keep it either.
        conversation.apply([stored(3, at: 3)])
        conversation.load([stored(1)], deleted: [3])
        XCTAssertEqual(conversation.messages.map(\.itemID), [1])
    }

    func testAMessageWrittenHereGainsItsPreviewAndKeepsItOnceStored() {
        var conversation = Conversation()
        let local = ChatMessage.local(text: "See https://example.com")
        conversation.append(local)
        let preview = LinkPreview(address: "https://example.com", title: "A page")
        conversation.setLinkPreview(preview, of: local.id)
        XCTAssertEqual(conversation.messages.first?.linkPreview, preview)
        XCTAssertEqual(conversation.newMessageCount, 1)
        conversation.resolve(local.id, with: .stored(itemID: 7, isOutgoing: true, text: local.text, date: local.date, linkPreview: preview))
        XCTAssertEqual(conversation.messages.map(\.id), [local.id])
        XCTAssertEqual(conversation.messages.first?.linkPreview, preview)
    }

    func testPreviewsSurviveUpdatesAndReloads() {
        let preview = LinkPreview(address: "https://example.com", title: "A page")
        let received = ChatMessage.stored(itemID: 3, isOutgoing: false, text: "https://example.com", date: Date(timeIntervalSince1970: 3),
                                          linkPreview: preview)
        var conversation = Conversation()
        conversation.load([received])
        conversation.apply([received])
        XCTAssertEqual(conversation.messages.first?.linkPreview, preview)
        conversation.load([received])
        XCTAssertEqual(conversation.messages.first?.linkPreview, preview)
    }

    func testAMessageDeletedBeforeItIsHandedOverNeverGoes() {
        var conversation = Conversation()
        let local = ChatMessage.local(text: "See https://example.com")
        conversation.append(local)
        XCTAssertFalse(conversation.dropCancelledSend(local.id))
        conversation.remove(local.id)
        XCTAssertTrue(conversation.dropCancelledSend(local.id))
        // Nothing is left waiting for the engine to store it.
        XCTAssertFalse(conversation.dropCancelledSend(local.id))
        conversation.setLinkPreview(LinkPreview(address: "https://example.com", title: "A page"), of: local.id)
        XCTAssertEqual(conversation.messages, [])
    }

    func testAMessageDroppedBeforeAClearingThatIsRefusedComesBackFailed() {
        var conversation = Conversation(messages: [stored(1)])
        let waiting = ChatMessage.local(text: "See https://example.com")
        let sending = ChatMessage.local(text: "On its way")
        conversation.append(waiting)
        conversation.append(sending)
        let removed = conversation.removeAll()
        // The first was still waiting for its page and is dropped; the second is with the engine.
        XCTAssertTrue(conversation.dropCancelledSend(waiting.id))
        conversation.restore(removed)
        XCTAssertEqual(conversation.messages.map(\.id), ["item-1", waiting.id, sending.id])
        // Nothing will send the dropped one, so it offers Retry; the other still arrives.
        XCTAssertEqual(conversation.messages.map(\.isFailed), [false, true, false])
        conversation.resolve(sending.id, with: stored(2, at: 2))
        XCTAssertEqual(conversation.messages.map(\.itemID), [1, nil, 2])
    }
}
