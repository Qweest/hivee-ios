import XCTest
@testable import HiveeEngineWire

final class NotificationWireTests: XCTestCase {
    private func reply(_ name: String, _ json: String) -> EngineReply {
        EngineReply(name: name, payload: Data(json.utf8))
    }

    func testTokenIsLowercaseHex() {
        let token = PushToken(environment: .development, deviceToken: Data([0x00, 0x0f, 0xab, 0xff]))
        XCTAssertEqual(token.hex, "000fabff")
        XCTAssertEqual(token.wire, "apns_dev 000fabff")
        XCTAssertEqual(PushToken(environment: .production, deviceToken: Data([1])).wire, "apns_prod 01")
    }

    func testCommands() {
        let token = PushToken(environment: .development, deviceToken: Data([0xab, 0xcd]))
        XCTAssertEqual(NotificationWire.registerCommand(token), "/_ntf register apns_dev abcd INSTANT")
        XCTAssertEqual(NotificationWire.verifyCommand(token, PushVerification(nonce: "n0nce", code: "c0de")),
                       "/_ntf verify apns_dev abcd n0nce c0de")
        XCTAssertEqual(NotificationWire.tokenCommand, "/_ntf get")
    }

    func testStatuses() throws {
        XCTAssertEqual(try NotificationWire.status(reply("ntfTokenStatus", #"{"status":"REGISTERED"}"#)), .registered)
        XCTAssertEqual(try NotificationWire.status(reply("ntfTokenStatus", #"{"status":"ACTIVE"}"#)), .active)
        XCTAssertEqual(try NotificationWire.status(reply("ntfTokenStatus", #"{"status":"INVALID"}"#)), .invalid(reason: nil))
        XCTAssertEqual(try NotificationWire.status(reply("ntfTokenStatus", #"{"status":"INVALID,TOPIC"}"#)), .invalid(reason: "TOPIC"))
        XCTAssertThrowsError(try NotificationWire.status(reply("ntfTokenStatus", #"{"status":"SOMETHING"}"#)))
        XCTAssertThrowsError(try NotificationWire.status(reply("cmdOk", "{}")))
    }

    func testSavedToken() throws {
        let saved = try NotificationWire.token(reply("ntfToken", #"""
        {"token":{"pushProvider":"apns_dev","token":"abcd"},"status":"ACTIVE","ntfMode":"INSTANT",
         "ntfServer":"ntf://abc=@smp.example.space:5225"}
        """#))
        XCTAssertEqual(saved.status, .active)
        XCTAssertEqual(saved.token, PushToken(environment: .development, hex: "abcd"))
        XCTAssertEqual(NotificationWire.deleteCommand(saved.token!), "/_ntf delete apns_dev abcd")
        XCTAssertNoThrow(try NotificationWire.validateOK(reply("cmdOk", "{}")))
        XCTAssertNil(try NotificationWire.token(reply("ntfToken", #"{"token":{"pushProvider":"apns_null","token":"test"},"status":"NEW","ntfServer":"s"}"#)).token)
        XCTAssertEqual(NotificationWire.host(saved.server), "smp.example.space:5225")
        XCTAssertEqual(NotificationWire.host("ntf://k=@ntf3.simplex.im,abc.onion"), "ntf3.simplex.im")
        XCTAssertThrowsError(try NotificationWire.token(reply("ntfToken", #"{"status":"ACTIVE"}"#)))
    }

    func testVerificationPush() throws {
        XCTAssertEqual(NotificationWire.verification(["aps": ["content-available": 1],
                                                      "notificationData": ["nonce": "abc-_", "verification": "xyz="]]),
                       PushVerification(nonce: "abc-_", code: "xyz="))
        XCTAssertNil(NotificationWire.verification(["notificationData": ["checkMessages": true]]))
        XCTAssertNil(NotificationWire.verification(["notificationData": ["nonce": "a b", "verification": "c"]]))
        XCTAssertNil(NotificationWire.verification(["aps": ["alert": "hi"]]))
        XCTAssertNoThrow(try NotificationWire.validateOK(reply("cmdOk", "{}")))
        XCTAssertThrowsError(try NotificationWire.validateOK(reply("chatCmdError", "{}")))
    }

    // MARK: Message pushes

    func testPointer() {
        let pointer = NotificationWire.pointer(["aps": ["mutable-content": 1, "alert": "x"],
                                                "notificationData": ["nonce": "abc", "message": "def="]])
        XCTAssertEqual(pointer?.nonce, "abc")
        XCTAssertEqual(pointer?.message, "def=")
        XCTAssertNil(NotificationWire.pointer(["notificationData": ["nonce": "a", "verification": "b"]]))
        XCTAssertEqual(NotificationWire.connectionsCommand(nonce: "n", message: "m"), "/_ntf conns n m")
    }

    func testConnections() throws {
        let connections = try NotificationWire.connections(reply("ntfConns", #"""
        {"ntfConns":[
          {"user":{"userId":1},"agentConnId":"YWJj","agentDbQueueId":4,
           "connEntity":{"_owsf":true,"rcvDirectMsgConnection":{"entityConnection":{},"contact":{"contactId":7}}},
           "expectedMsg_":{"msgId":"bXNn","msgTs":"2026-11-28T10:00:00.123456Z"}},
          {"user":{"userId":1},"agentConnId":"ZGVm","agentDbQueueId":5,
           "connEntity":{"_owsf":true,"rcvGroupMsgConnection":{"entityConnection":{}}}},
          {"agentConnId":"bad id","agentDbQueueId":6,"connEntity":{}}
        ]}
        """#))
        XCTAssertEqual(connections, [
            PushConnection(contactID: 7, agentConnectionID: "YWJj", queueID: 4,
                           expected: .init(messageID: "bXNn", timestamp: "2026-11-28T10:00:00.123456Z")),
            PushConnection(contactID: nil, agentConnectionID: "ZGVm", queueID: 5, expected: nil),
        ])
        XCTAssertEqual(NotificationWire.fetchCommand(connections),
                       "/_ntf conn messages YWJj:4:2026-11-28T10:00:00.123456Z")
        XCTAssertNil(NotificationWire.fetchCommand([connections[1]]))
        XCTAssertThrowsError(try NotificationWire.connections(reply("cmdOk", "{}")))
    }

    func testFetchedAndProcessed() throws {
        XCTAssertEqual(try NotificationWire.fetched(reply("connNtfMessages", #"""
        {"receivedMsgs":[{"_owsf":true,"info":{"ntfMsgInfo":{"msgId":"a","msgTs":"t"}}},{"_owsf":true,"info":{}},
                         {"_owsf":true,"error":{"ntfMsgError":{}}},{"info":{"ntfMsgInfo":{"msgId":"b","msgTs":"t"}}}]}
        """#)), [.message(id: "a"), .empty, .failed, .message(id: "b")])
        let processed = NotificationWire.processed(reply("ntfMessage", #"""
        {"user":{"userId":1},"connEntity":{"_owsf":true,"rcvDirectMsgConnection":{"contact":{"contactId":7}}},
         "ntfMessage":{"msgId":"bXNn","msgTs_":"2026-11-28T10:00:00Z"}}
        """#))
        XCTAssertEqual(processed, "bXNn")
        XCTAssertNil(NotificationWire.processed(reply("newChatItems", "{}")))
    }

    func testRoomLookup() {
        let rooms = Data(#"""
        [{"room":{"id":"4264D997-1DA5-4053-973F-2889159EC9E3","name":"Velvet Gateway","emoji":"🌼","paletteIndex":0,"createdAt":0},
          "connection":{"userID":1,"connectionID":3,"contactID":7,"stage":"ready"}},
         {"room":{"id":"5264D997-1DA5-4053-973F-2889159EC9E3","name":"No Contact","emoji":"🦊"}},
         {"broken":true}]
        """#.utf8)
        XCTAssertEqual(NotificationWire.room(contactID: 7, in: rooms),
                       NotificationRoom(id: UUID(uuidString: "4264D997-1DA5-4053-973F-2889159EC9E3")!,
                                        name: "Velvet Gateway", emoji: "🌼", contactID: 7, connectionID: 3))
        XCTAssertNil(NotificationWire.room(contactID: 8, in: rooms))
        // A room saved before the app saw its contact is found by the connection it grew from.
        let unsaved = Data(#"[{"room":{"id":"4264D997-1DA5-4053-973F-2889159EC9E3","name":"New","emoji":"🐝"},"connection":{"userID":1,"connectionID":9,"stage":"connecting"}}]"#.utf8)
        XCTAssertEqual(NotificationWire.room(contactID: 9, in: unsaved)?.name, "New")
        XCTAssertNil(NotificationWire.room(contactID: 7, in: Data("nonsense".utf8)))
    }

    func testPreviewText() {
        func message(_ text: String, file: EngineFile? = nil, media: EngineMedia? = nil, voice: Int? = nil) -> EngineMessage {
            EngineMessage(itemID: 1, contactID: 7, isOutgoing: false, text: text, date: .now, isFailed: false,
                          file: file, media: media, voiceDuration: voice)
        }
        let file = EngineFile(fileID: 1, name: "plan.pdf", size: 1, path: nil, status: .offered)
        XCTAssertEqual(NotificationWire.preview(message("  Hello  ")), "Hello")
        XCTAssertEqual(NotificationWire.preview(message("", file: file)), "plan.pdf")
        XCTAssertEqual(NotificationWire.preview(message("", file: file, media: EngineMedia(kind: .photo, preview: Data()))), "Photo")
        XCTAssertEqual(NotificationWire.preview(message("", file: file, media: EngineMedia(kind: .video, preview: Data(), duration: 3))), "Video")
        XCTAssertEqual(NotificationWire.preview(message("", file: file, voice: 4)), "Voice message")
        XCTAssertEqual(NotificationWire.preview(message("Look", file: file, media: EngineMedia(kind: .photo, preview: Data()))), "Look")
    }
}
