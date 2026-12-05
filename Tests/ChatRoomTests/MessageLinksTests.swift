import XCTest
@testable import ChatRoomCore

final class MessageLinksTests: XCTestCase {
    private func found(_ text: String) -> [[String]] {
        MessageLinks.links(in: text).map { [String(text[$0.range]), $0.url.absoluteString] }
    }

    func testFindsWebLinksWithoutTrailingPunctuation() {
        XCTAssertEqual(found("See https://example.com/a?b=1. Then call"), [["https://example.com/a?b=1", "https://example.com/a?b=1"]])
        XCTAssertEqual(found("http://a.example and https://b.example!"),
                       [["http://a.example", "http://a.example"], ["https://b.example", "https://b.example"]])
    }

    func testAddressWithoutSchemeOpensAsHTTPS() {
        XCTAssertEqual(found("go to example.com now"), [["example.com", "https://example.com"]])
    }

    func testFindsEmailAddresses() {
        XCTAssertEqual(found("mail me at a@b.co!"), [["a@b.co", "mailto:a@b.co"]])
    }

    func testFindsHiveeInviteLinksOnly() {
        let invite = "hivee://invite?link=aHR0cHM6Ly9zbXAuZXhhbXBsZS9pI3ByZXZpZXc"
        XCTAssertEqual(found("Join: \(invite) 🙌"), [[invite, invite]])
        XCTAssertEqual(found("hivee://settings?x=1"), [])
    }

    func testLeavesOtherSchemesAsText() {
        XCTAssertEqual(found("ftp://x.example/z file:///etc/hosts tel:+123456789 simplex:/invitation#/?v=2-7"), [])
    }

    func testPlainTextHasNoLinks() {
        XCTAssertEqual(found(""), [])
        XCTAssertEqual(found("Yes 🙌 see you at 8"), [])
    }

    func testRangesSurviveEmojiBeforeTheLink() {
        let text = "👨‍👩‍👧 привет https://example.com/путь ок"
        let links = MessageLinks.links(in: text)
        XCTAssertEqual(links.map { String(text[$0.range]) }, ["https://example.com/путь"])
    }

    func testSpokenNameIsSiteForWebLinks() {
        let text = "https://www.example.com/a/long/path?x=1 or a@b.co"
        let links = MessageLinks.links(in: text)
        XCTAssertEqual(links.map { $0.spokenName(in: text) }, ["www.example.com", "a@b.co"])
    }

    func testPreviewOpensTheLinkWrittenInTheText() {
        // Whatever the preview claims, the card leads where the text does.
        XCTAssertEqual(MessageLinks.previewTarget(text: "See example.com/menu", address: "https://bank.example/login")?.absoluteString,
                       "https://example.com/menu")
        XCTAssertEqual(MessageLinks.previewTarget(text: "a@b.co then https://b.example", address: "")?.absoluteString,
                       "https://b.example")
    }

    func testPreviewFallsBackToItsOwnWebAddress() {
        XCTAssertEqual(MessageLinks.previewTarget(text: "Look", address: " https://example.com/a ")?.absoluteString, "https://example.com/a")
        XCTAssertNil(MessageLinks.previewTarget(text: "Look", address: "javascript:alert(1)"))
        XCTAssertNil(MessageLinks.previewTarget(text: "Look", address: "hivee://invite?link=abc"))
        XCTAssertNil(MessageLinks.previewTarget(text: "Look", address: ""))
    }

    func testSiteNameDropsLeadingWWW() {
        XCTAssertEqual(MessageLinks.siteName(of: URL(string: "https://www.Example.com/a?b")!), "Example.com")
        XCTAssertEqual(MessageLinks.siteName(of: URL(string: "https://tables.example.com")!), "tables.example.com")
    }

    func testOnlyAnHTTPSLinkIsSentWithAPreview() {
        XCTAssertEqual(MessageLinks.pageToPreview(in: "a@b.co then https://b.example/x and https://c.example")?.absoluteString,
                       "https://b.example/x")
        // The first web link decides: one that isn't secure gets no preview, nor does a later one.
        XCTAssertNil(MessageLinks.pageToPreview(in: "http://a.example then https://b.example"))
        XCTAssertNil(MessageLinks.pageToPreview(in: "hivee://invite?link=abc"))
        XCTAssertNil(MessageLinks.pageToPreview(in: "No links"))
        // An address on this device or its own network is never asked.
        XCTAssertNil(MessageLinks.pageToPreview(in: "https://192.168.1.1/admin"))
        XCTAssertNil(MessageLinks.pageToPreview(in: "https://nas.local/files"))
    }
}
