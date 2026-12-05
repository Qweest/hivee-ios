import XCTest
@testable import ChatRoomCore

final class LinkPreviewPageTests: XCTestCase {
    func testReadsTheSharingTitleAndPicture() {
        let page = LinkPreviewPage.parse("""
        <html><head><title>Plain title</title>
        <meta property="og:title" content="Tom &amp; Jerry&#39;s &#x201C;menu&#x201D;">
        <meta content='/img/card.jpg?a=1&amp;b=2' property='og:image'>
        </head><body></body></html>
        """)
        XCTAssertEqual(page, LinkPreviewPage(title: "Tom & Jerry's “menu”", image: "/img/card.jpg?a=1&b=2"))
    }

    func testFallsBackToTwitterTagsThenTheTitleElement() {
        XCTAssertEqual(LinkPreviewPage.parse(#"<meta name="twitter:title" content="From Twitter"><meta name=twitter:image content=https://a.example/i.png>"#),
                       LinkPreviewPage(title: "From Twitter", image: "https://a.example/i.png"))
        XCTAssertEqual(LinkPreviewPage.parse("<HEAD><TITLE lang=en>\n  A   page\n about <b>things</b> </TITLE></HEAD>"),
                       LinkPreviewPage(title: "A page about things", image: nil))
        // An empty sharing title doesn't hide the page's own.
        XCTAssertEqual(LinkPreviewPage.parse(#"<meta property="og:title" content=" "><title>Own</title>"#).title, "Own")
    }

    func testReadsOnlyTheHead() {
        let page = LinkPreviewPage.parse(#"<head><title>Real</title></head><body><meta property="og:title" content="In the body">"#
            + #"<meta property="og:image" content="https://a.example/body.png"></body>"#)
        XCTAssertEqual(page, LinkPreviewPage(title: "Real", image: nil))
    }

    func testAPageThatSaysNothingHasNoPreview() {
        XCTAssertEqual(LinkPreviewPage.parse(""), LinkPreviewPage())
        XCTAssertEqual(LinkPreviewPage.parse("<p>Hello</p>"), LinkPreviewPage())
        XCTAssertEqual(LinkPreviewPage.parse(#"<meta property="og:title">"#), LinkPreviewPage())
    }

    func testCutsALongTitleAtAWord() {
        let title = LinkPreviewPage.parse("<title>" + Array(repeating: "word", count: 60).joined(separator: " ") + "</title>").title
        XCTAssertLessThanOrEqual(title.count, LinkPreviewPage.maxTitleLength)
        XCTAssertTrue(title.hasSuffix("word…"))
        let unbroken = LinkPreviewPage.parse("<title>" + String(repeating: "x", count: 500) + "</title>").title
        XCTAssertEqual(unbroken.count, LinkPreviewPage.maxTitleLength)
    }

    func testLeavesUnknownEntitiesAsWritten() {
        XCTAssertEqual(LinkPreviewPage.decodeEntities("a &bogus; b &amp; c &#0; d & e"), "a &bogus; b & c \u{0} d & e")
    }

    func testOnlyPublicSecureSitesAreAsked() {
        for address in ["https://example.com/a", "https://www.Example.co.uk", "https://xn--e1afmkfd.xn--p1ai/"] {
            XCTAssertTrue(LinkPreviewPage.isPublic(URL(string: address)!), address)
        }
        for address in ["http://example.com", "https://192.168.1.1/admin", "https://127.0.0.1", "https://[::1]/", "https://[fe80::1]/",
                        "https://localhost/x", "https://printer.local", "https://dev.localhost", "https://router", "https://0x7f.0.0.1",
                        "https://2130706433"] {
            XCTAssertFalse(LinkPreviewPage.isPublic(URL(string: address)!), address)
        }
    }

    func testReadsTheEncodingAPageNamesForItself() {
        XCTAssertEqual(LinkPreviewPage.declaredCharset(in: "<head><meta charset=\"windows-1251\"><title>x</title>"), "windows-1251")
        XCTAssertEqual(LinkPreviewPage.declaredCharset(in: "<META http-equiv='Content-Type' content='text/html; charset=Shift_JIS'>"), "Shift_JIS")
        XCTAssertEqual(LinkPreviewPage.declaredCharset(in: "<meta charset=utf-8 />"), "utf-8")
        XCTAssertNil(LinkPreviewPage.declaredCharset(in: "<title>charset=nothing</title><meta name=\"a\" content=\"b\">"))
    }
}
