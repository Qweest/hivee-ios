import XCTest
@testable import HiveeEngineWire

final class MessageWireTests: XCTestCase {
    private func reply(_ name: String, _ json: String) -> EngineReply {
        EngineReply(name: name, payload: Data(json.utf8))
    }

    private func item(id: Int, direction: String = "sndMsgContent", text: String = "Hi",
                      status: String = #"{"sndNew":{}}"#, deleted: String = "null") -> String {
        #"{"meta":{"itemId":\#(id),"itemTs":"2026-11-13T10:00:00.123Z","itemStatus":\#(status),"itemDeleted":\#(deleted)},"#
            + #""content":{"\#(direction)":{"msgContent":{"type":"text","text":"\#(text)"}}}}"#
    }

    private func wrapped(_ item: String, contactID: Int = 9) -> String {
        #"{"chatInfo":{"direct":{"contact":{"contactId":\#(contactID)}}},"chatItem":\#(item)}"#
    }

    func testCommands() throws {
        XCTAssertEqual(try MessageWire.sendCommand(contactID: 9, text: "Hi \"there\""),
                       #"/_send @9 json [{"mentions":{},"msgContent":{"text":"Hi \"there\"","type":"text"}}]"#)
        XCTAssertEqual(MessageWire.historyCommand(contactID: 9, count: 200), "/_get chat @9 count=200")
        XCTAssertEqual(MessageWire.deleteCommand(contactID: 9, itemIDs: [3, 4]), "/_delete item @9 3,4 internal")
    }

    func testSentReplyGivesTheStoredMessage() throws {
        let sent = try MessageWire.sent(reply("newChatItems", #"{"user":{"userId":1},"chatItems":["# + wrapped(item(id: 5)) + "]}"))
        XCTAssertEqual(sent.itemID, 5)
        XCTAssertEqual(sent.contactID, 9)
        XCTAssertTrue(sent.isOutgoing)
        XCTAssertEqual(sent.text, "Hi")
        XCTAssertFalse(sent.isFailed)
        XCTAssertEqual(sent.date.timeIntervalSince1970, 1_794_564_000.123, accuracy: 0.001)
        XCTAssertThrowsError(try MessageWire.sent(reply("chatCmdError", "{}")))
    }

    func testHistoryKeepsTextMessagesInOrder() throws {
        let other = #"{"meta":{"itemId":3,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"content":{"rcvDirectEvent":{}}}"#
        let history = try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["#
            + [item(id: 1), item(id: 2, direction: "rcvMsgContent", status: #"{"rcvNew":{}}"#), other,
               item(id: 4, deleted: #"{"deleted":{}}"#)].joined(separator: ",") + "]}}"))
        XCTAssertEqual(history.map(\.itemID), [1, 2])
        XCTAssertEqual(history.map(\.isOutgoing), [true, false])
        XCTAssertNil(history[0].contactID)
    }

    func testFailuresAndWarnings() throws {
        func status(_ json: String) throws -> Bool {
            try MessageWire.history(reply("apiChat", #"{"chat":{"chatItems":["# + item(id: 1, status: json) + "]}}"))[0].isFailed
        }
        XCTAssertTrue(try status(#"{"sndError":{"agentError":"auth"}}"#))
        XCTAssertTrue(try status(#"{"sndErrorAuth":{}}"#))
        // The engine keeps retrying after a warning.
        XCTAssertFalse(try status(#"{"sndWarning":{"agentError":"quota"}}"#))
        XCTAssertFalse(try status(#"{"type":"sndSent","sndProgress":"complete"}"#))
    }

    func testEventsAreFilteredByProfile() {
        let body = #"{"user":{"userId":1},"chatItems":["# + wrapped(item(id: 7, direction: "rcvMsgContent")) + "]}"
        XCTAssertEqual(MessageWire.messages(in: reply("newChatItems", body), userID: 1).map(\.itemID), [7])
        XCTAssertTrue(MessageWire.messages(in: reply("newChatItems", body), userID: 2).isEmpty)
        XCTAssertTrue(MessageWire.messages(in: reply("contactConnected", body), userID: 1).isEmpty)
        let updated = #"{"user":{"userId":1},"chatItem":"# + wrapped(item(id: 7)) + "}"
        XCTAssertEqual(MessageWire.messages(in: reply("chatItemUpdated", updated), userID: 1).map(\.itemID), [7])
    }

    func testDeletion() {
        XCTAssertNoThrow(try MessageWire.validateDeletion(reply("chatItemsDeleted", "{}")))
        XCTAssertThrowsError(try MessageWire.validateDeletion(reply("chatCmdError", "{}")))
    }

    func testUnreadCountsAndReadCommand() throws {
        let chats = reply("apiChats", #"""
        {"chats":[{"chatInfo":{"direct":{"contact":{"contactId":9}}},"chatStats":{"unreadCount":3,"minUnreadItemId":1}},
                  {"chatInfo":{"direct":{"contact":{"contactId":10}}},"chatStats":{"unreadCount":0}},
                  {"chatInfo":{"contactConnection":{"contactConnection":{"pccConnId":8}}},"chatStats":{"unreadCount":0}}]}
        """#)
        XCTAssertEqual(try MessageWire.unreadCounts(inChats: chats), [9: 3])
        XCTAssertThrowsError(try MessageWire.unreadCounts(inChats: reply("apiChat", "{}")))
        XCTAssertEqual(MessageWire.readCommand(contactID: 9, itemIDs: [4, 5]), "/_read chat items @9 4,5")
        XCTAssertNoThrow(try MessageWire.validateRead(reply("itemsReadForChat", "{}")))
        XCTAssertThrowsError(try MessageWire.validateRead(reply("chatCmdError", "{}")))
    }

    func testHiddenUnreadItems() {
        let rcvNew = #"{"rcvNew":{}}"#
        let undecryptable = #"{"meta":{"itemId":3,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvNew":{}}},"#
            + #""content":{"rcvDecryptionError":{}}}"#
        let readEvent = #"{"meta":{"itemId":6,"itemTs":"2026-11-13T10:00:00Z","itemStatus":{"rcvRead":{}}},"#
            + #""content":{"rcvDirectEvent":{}}}"#
        let items = [item(id: 1), item(id: 2, direction: "rcvMsgContent", status: rcvNew), undecryptable,
                     item(id: 4, direction: "rcvMsgContent", status: rcvNew, deleted: #"{"deleted":{}}"#),
                     item(id: 5, direction: "sndMsgContent", deleted: #"{"deleted":{}}"#), readEvent]
        let history = reply("apiChat", #"{"chat":{"chatItems":["# + items.joined(separator: ",") + "]}}")
        // Shown messages, sent items and items already read are left alone.
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: history), [3, 4])
        XCTAssertEqual(MessageWire.hiddenUnread(inHistory: reply("chatCmdError", "{}")), [])

        let event = #"{"user":{"userId":1},"chatItems":["# + [wrapped(undecryptable, contactID: 9),
            wrapped(item(id: 2, direction: "rcvMsgContent", status: rcvNew), contactID: 9),
            wrapped(item(id: 4, direction: "rcvMsgContent", status: rcvNew, deleted: #"{"deleted":{}}"#), contactID: 10)]
            .joined(separator: ",") + "]}"
        XCTAssertEqual(MessageWire.hiddenUnread(in: reply("newChatItems", event), userID: 1), [9: [3], 10: [4]])
        XCTAssertEqual(MessageWire.hiddenUnread(in: reply("newChatItems", event), userID: 2), [:])
        XCTAssertEqual(MessageWire.hiddenUnread(in: reply("contactConnected", event), userID: 1), [:])
    }
}
