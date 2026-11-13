import XCTest
@testable import HiveeEngineWire

final class ConnectionWireTests: XCTestCase {
    private func reply(_ name: String, _ json: String) -> EngineReply {
        EngineReply(name: name, payload: Data(json.utf8))
    }

    func testCommands() {
        XCTAssertEqual(ConnectionWire.planCommand(userID: 1, link: "https://smp.example/i#a"), "/_connect plan 1 https://smp.example/i#a")
        XCTAssertEqual(ConnectionWire.connectCommand(userID: 1, fullLink: "simplex:/invitation#f", shortLink: "https://s/i#a"),
                       "/_connect 1 incognito=off simplex:/invitation#f https://s/i#a")
        XCTAssertEqual(ConnectionWire.connectCommand(userID: 1, fullLink: "simplex:/invitation#f", shortLink: nil),
                       "/_connect 1 incognito=off simplex:/invitation#f")
        XCTAssertEqual(ConnectionWire.chatsCommand(userID: 2), "/_get chats 2 pcc=on")
        XCTAssertEqual(ConnectionWire.deleteContactCommand(contactID: 9, notify: false), "/_delete @9 full notify=off")
        XCTAssertEqual(ConnectionWire.deleteContactCommand(contactID: 9, notify: true), "/_delete @9 full notify=on")
        XCTAssertTrue(ConnectionWire.needsPlan("https://smp.example/i#a"))
        XCTAssertFalse(ConnectionWire.needsPlan("simplex:/invitation#full"))
    }

    func testPlanOutcomes() throws {
        let links = #""connLink":{"connFullLink":"simplex:/invitation#f","connShortLink":"https://s/i#a"}"#
        func plan(_ body: String) throws -> JoinPlan {
            try ConnectionWire.plan(reply("connectionPlan", #"{"#+links+#","connectionPlan":{"invitationLink":{"invitationLinkPlan":"#+body+"}}}"))
        }
        XCTAssertEqual(try plan(#"{"ok":{}}"#), .connect(fullLink: "simplex:/invitation#f", shortLink: "https://s/i#a"))
        XCTAssertEqual(try plan(#"{"ownLink":{}}"#), .ownLink)
        XCTAssertEqual(try plan(#"{"known":{"contact":{"contactId":7}}}"#), .known(contactID: 7))
        XCTAssertEqual(try plan(#"{"connecting":{}}"#), .known(contactID: nil))
    }

    func testNonInvitationLinksAreRejected() {
        let address = reply("connectionPlan", #"{"connLink":{"connFullLink":"simplex:/contact#x"},"connectionPlan":{"contactAddress":{}}}"#)
        XCTAssertThrowsError(try ConnectionWire.plan(address)) { XCTAssertEqual($0 as? EngineFailure, .invalidLink) }
        XCTAssertThrowsError(try ConnectionWire.plan(reply("chatCmdError", "{}")))
    }

    func testJoinedConnection() throws {
        XCTAssertEqual(try ConnectionWire.joinedConnectionID(reply("sentConfirmation", #"{"connection":{"pccConnId":12}}"#)), 12)
        XCTAssertEqual(try ConnectionWire.joinedConnectionID(reply("sentInvitation", #"{"connection":{"pccConnId":13}}"#)), 13)
        XCTAssertThrowsError(try ConnectionWire.joinedConnectionID(reply("invitation", #"{"connection":{"pccConnId":1}}"#)))
    }

    func testContactReadiness() throws {
        var object: [String: Any] = ["contactId": Int64(9), "contactStatus": "active",
                                     "activeConn": ["connId": Int64(7), "connStatus": "ready"]]
        XCTAssertEqual(ConnectionWire.contact(object), EngineContact(contactID: 9, connectionID: 7, isReady: true))
        object["activeConn"] = ["connId": Int64(7), "connStatus": ["joined": [:]]]
        XCTAssertEqual(ConnectionWire.contact(object)?.isReady, false)
        object["activeConn"] = ["connId": Int64(7), "connStatus": "ready"]
        object["contactStatus"] = "deleted"
        XCTAssertEqual(ConnectionWire.contact(object)?.isReady, false)
        XCTAssertEqual(ConnectionWire.contact(object)?.isDeletedByContact, true)
    }

    func testDeletedByContactEvent() {
        // The engine sends the contact marked deleted, with its connection marked deleted too.
        let body = #"{"user":{"userId":1},"contact":{"contactId":9,"contactStatus":"deleted","activeConn":{"connId":7,"connStatus":"deleted"}}}"#
        XCTAssertEqual(ConnectionWire.contact(in: reply("contactDeletedByContact", body), userID: 1),
                       EngineContact(contactID: 9, connectionID: 7, isReady: false, isDeletedByContact: true))
        XCTAssertTrue(ConnectionWire.connectionEvents.contains("contactDeletedByContact"))
        // A late "connected" event does not undo the deletion.
        XCTAssertEqual(ConnectionWire.contact(in: reply("contactConnected", body), userID: 1)?.isReady, false)
    }

    func testEventsAreFilteredByProfileAndConnectedIsFinal() {
        let body = #"{"user":{"userId":1},"contact":{"contactId":9,"contactStatus":"active","activeConn":{"connId":7,"connStatus":"joined"}}}"#
        XCTAssertEqual(ConnectionWire.contact(in: reply("contactConnecting", body), userID: 1),
                       EngineContact(contactID: 9, connectionID: 7, isReady: false))
        XCTAssertEqual(ConnectionWire.contact(in: reply("contactConnected", body), userID: 1)?.isReady, true)
        XCTAssertNil(ConnectionWire.contact(in: reply("contactConnecting", body), userID: 2))
        XCTAssertNil(ConnectionWire.contact(in: reply("newChatItems", #"{"user":{"userId":1}}"#), userID: 1))
    }

    func testChatsListDirectContacts() throws {
        let chats = reply("apiChats", #"""
        {"chats":[{"chatInfo":{"direct":{"contact":{"contactId":9,"contactStatus":"active","activeConn":{"connId":7,"connStatus":"ready"}}}}},
                  {"chatInfo":{"contactConnection":{"contactConnection":{"pccConnId":8}}}}]}
        """#)
        XCTAssertEqual(try ConnectionWire.contacts(inChats: chats), [EngineContact(contactID: 9, connectionID: 7, isReady: true)])
        XCTAssertNoThrow(try ConnectionWire.validateContactDeletion(reply("contactDeleted", "{}")))
        XCTAssertThrowsError(try ConnectionWire.validateContactDeletion(reply("contactConnectionDeleted", "{}")))
    }
}
