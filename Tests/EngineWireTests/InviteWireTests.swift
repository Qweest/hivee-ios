import XCTest
@testable import HiveeEngineWire

final class InviteWireTests: XCTestCase {
    func testCreateAndDeleteCommands() {
        XCTAssertEqual(InviteWire.createCommand(userID: 3), "/_connect 3 incognito=off")
        XCTAssertEqual(InviteWire.deleteCommand(connectionID: 21), "/_delete :21")
    }

    func testInvitationPrefersShortLink() throws {
        let reply = EngineReply(name: "invitation", payload: Data(#"""
        {"connection":{"pccConnId":21,"pccAgentConnId":"agent"},
         "connLinkInvitation":{"connFullLink":"simplex:/invitation#full","connShortLink":"https://smp.example/i#short"}}
        """#.utf8))
        let invitation = try InviteWire.invitation(reply)
        XCTAssertEqual(invitation.connectionID, 21)
        XCTAssertEqual(invitation.fullLink, "simplex:/invitation#full")
        XCTAssertEqual(invitation.preferredLink, "https://smp.example/i#short")
    }

    func testInvitationFallsBackToFullLink() throws {
        let reply = EngineReply(name: "invitation", payload: Data(#"""
        {"connection":{"pccConnId":4},"connLinkInvitation":{"connFullLink":"simplex:/invitation#full","connShortLink":""}}
        """#.utf8))
        XCTAssertEqual(try InviteWire.invitation(reply).preferredLink, "simplex:/invitation#full")
    }

    func testUnexpectedRepliesAreRejected() {
        let missingLink = EngineReply(name: "invitation", payload: Data(#"{"connection":{"pccConnId":4}}"#.utf8))
        let otherReply = EngineReply(name: "sentConfirmation", payload: Data(#"{"connection":{"pccConnId":4}}"#.utf8))
        XCTAssertThrowsError(try InviteWire.invitation(missingLink))
        XCTAssertThrowsError(try InviteWire.invitation(otherReply))
        XCTAssertNoThrow(try InviteWire.validateDeletion(EngineReply(name: "contactConnectionDeleted", payload: Data("{}".utf8))))
        XCTAssertThrowsError(try InviteWire.validateDeletion(EngineReply(name: "contactDeleted", payload: Data("{}".utf8))))
    }

    func testShareURLRoundTripsAndNeedsNoEscaping() throws {
        // Bytes chosen so standard base64 would contain "+", "/" and "=" padding.
        for link in ["https://smp.example/i#short", "simplex:/invitation#/?v=2&data=a%2Bb~?>", "🌿 ok"] {
            let url = InviteLink.shareURL(for: link)
            XCTAssertEqual(url.scheme, "hivee")
            XCTAssertEqual(url.host, "invite")
            let value = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value)
            XCTAssertFalse(value.contains("+") || value.contains("/") || value.contains("="))
            XCTAssertFalse(url.absoluteString.contains("%"))
            XCTAssertEqual(InviteLink.engineLink(from: url), link)
        }
    }

    func testForeignAndMalformedLinksAreRejected() {
        for string in ["https://simplex.chat/invitation#x", "hivee://other?link=aGk", "hivee://invite/extra?link=aGk",
                       "hivee://invite?link=aGk&link=aGk", "hivee://invite?link=not+base64", "hivee://invite?link=",
                       "hivee://invite"] {
            XCTAssertNil(InviteLink.engineLink(from: URL(string: string)!), string)
        }
    }
}
