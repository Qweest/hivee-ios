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
        XCTAssertTrue(NotificationTokenStatus.confirmed.isWorking)
        XCTAssertFalse(NotificationTokenStatus.expired.isWorking)
        XCTAssertFalse(NotificationTokenStatus.invalid(reason: "BAD").isWorking)
    }

    func testSavedToken() throws {
        let saved = try NotificationWire.token(reply("ntfToken", #"""
        {"token":{"pushProvider":"apns_dev","token":"abcd"},"status":"ACTIVE","ntfMode":"INSTANT",
         "ntfServer":"ntf://abc=@smp.example.space:5225"}
        """#))
        XCTAssertEqual(saved.status, .active)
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
        XCTAssertNoThrow(try NotificationWire.validateVerification(reply("cmdOk", "{}")))
        XCTAssertThrowsError(try NotificationWire.validateVerification(reply("chatCmdError", "{}")))
    }
}
