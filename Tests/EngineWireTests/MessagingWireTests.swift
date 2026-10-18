import XCTest
@testable import HiveeEngineWire

final class MessagingWireTests: XCTestCase {
    func testInvitationWrapperRoundTripsWithoutChangingEnginePayload() throws {
        let original = "simplex:/invitation#/?v=4&smp=smp%3A%2F%2Fkey%40host&data=a%2Bb"
        let url = try XCTUnwrap(URL(string: InvitationLink.shareURL(for: original)))
        XCTAssertEqual(try InvitationLink.engineLink(from: url), original)
    }
    func testShortInvitationWrapperPreservesEndpointAndToken() throws {
        let original = "https://relay.example/i#token"
        let url = try XCTUnwrap(URL(string: InvitationLink.shareURL(for: original)))
        XCTAssertEqual(try InvitationLink.engineLink(from: url), original)
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.name, "link")
        XCTAssertFalse(url.absoluteString.contains("https"))
    }
    func testMalformedAndUnsupportedLaunchLinksAreRejected() {
        for url in ["hivee://invite?link=https://evil.test", "hivee://other?link=simplex:/invitation%23x", "hivee://invite?link=simplex:/invitation%23x&link=x", "https://simplex.chat",
                    "hivee://invite/a", "hivee://invite/invalid/token", "hivee://invite/a?link=x",
                    "hivee://invite?link=not-base64"] {
            XCTAssertThrowsError(try InvitationLink.engineLink(from: URL(string: url)!))
        }
    }
    func testDecodedPayloadIsLeftForTheEngineToValidate() throws {
        let payload = "not an invitation 😀"
        let url = try XCTUnwrap(URL(string: InvitationLink.shareURL(for: payload)))
        XCTAssertEqual(try InvitationLink.engineLink(from: url), payload)
    }
    func testCommandsJSONEscapeTextAndProfiles() throws {
        let text = "hello \"quoted\"\n🌿"
        let command = try MessagingWire.sendCommand(text: text, contactID: 7)
        let json = command.components(separatedBy: " json ")[1]
        let array = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])
        XCTAssertEqual((array[0]["msgContent"] as? [String: String])?["text"], text)
        let profile = try MessagingWire.createProfileCommand(nickname: "Hivee123")
        XCTAssertTrue(profile.hasPrefix("/_create user "))
        XCTAssertFalse(profile.contains("pastTimestamp\":true"))
    }
    func testInvitationConnectionIdentityAndFullLink() throws {
        let reply = EngineReply(name: "invitation", payload: Data(#"{"connection":{"pccConnId":21,"pccAgentConnId":"agent"},"connLinkInvitation":{"connFullLink":"simplex:/invitation#test"}}"#.utf8))
        let invite = try MessagingWire.invitation(reply)
        XCTAssertEqual(invite.connectionID, 21)
        XCTAssertEqual(invite.agentID, "agent")
        XCTAssertEqual(invite.fullLink, "simplex:/invitation#test")
    }
    func testContactReadyRequiresConnectionAndActiveContact() throws {
        var object: [String: Any] = ["contactId": Int64(9), "contactStatus": "active", "activeConn": ["connId": Int64(7), "agentConnId": "a", "connStatus": "ready"]]
        XCTAssertTrue(try XCTUnwrap(MessagingWire.contact(object)).ready)
        object["contactStatus"] = "deleted"
        XCTAssertFalse(try XCTUnwrap(MessagingWire.contact(object)).ready)
    }
    func testMessageDatesDirectionAndDeletion() throws {
        var object: [String: Any] = ["meta": ["itemId": Int64(2), "itemTs": "2026-10-11T12:00:00.123Z", "createdAt": "2026-10-11T12:01:00Z"],
            "content": ["rcvMsgContent": ["msgContent": ["type": "text", "text": "Hello"]]]]
        let item = try XCTUnwrap(MessagingWire.message(object))
        XCTAssertFalse(item.outgoing)
        XCTAssertEqual(item.text, "Hello")
        XCTAssertGreaterThan(item.storedAt, item.timestamp)
        var meta = try XCTUnwrap(object["meta"] as? [String: Any])
        meta["itemStatus"] = ["rcvNew": [:]]
        object["meta"] = meta
        XCTAssertTrue(try XCTUnwrap(MessagingWire.message(object)).isUnread)
        meta["itemStatus"] = ["rcvRead": [:]]
        object["meta"] = meta
        XCTAssertFalse(try XCTUnwrap(MessagingWire.message(object)).isUnread)
        object["meta"] = ["itemId": Int64(2), "itemDeleted": ["deleted": [:]]]
        XCTAssertNil(MessagingWire.message(object))
    }
}
