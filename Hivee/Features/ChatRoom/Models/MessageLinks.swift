import Foundation

/// A link in a message's text: where it is written, and what tapping it opens.
struct MessageLink: Equatable, Sendable {
    let range: Range<String.Index>
    let url: URL

    /// What VoiceOver calls it: a web link's site, or the link as written.
    func spokenName(in text: String) -> String {
        if url.scheme == "http" || url.scheme == "https", let host = url.host(percentEncoded: false) { return host }
        return String(text[range])
    }
}

/// Finds the links in a message's text, on this device, so a message shows them from the moment it
/// is written rather than once the engine has stored it. The engine's own marking is not used: it
/// knows web and SimpleX links only, not Hivee's invite links.
enum MessageLinks {
    /// What a link may open: web pages, email, and Hivee's invite links. Anything else the system
    /// detector finds (files, phone numbers, other apps' schemes) stays plain text.
    static let schemes: Set<String> = ["http", "https", "mailto", "hivee"]

    /// The page a message's preview card opens and names: the first web link written in the text,
    /// so the card can't lead anywhere the text doesn't; the preview's own address only when the
    /// text has no web link. Nil when neither is a web address, and then no card is shown.
    static func previewTarget(text: String, address: String) -> URL? {
        if let written = links(in: text).first(where: { isWeb($0.url) }) { return written.url }
        guard let url = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
              isWeb(url), url.host != nil else { return nil }
        return url
    }

    /// The page a message written here is sent with a preview of: the first web link in its text,
    /// if that is an `https` one on a public site (`LinkPreviewPage.isPublic`). Nil sends the
    /// message as plain text.
    static func pageToPreview(in text: String) -> URL? {
        guard let first = links(in: text).first(where: { isWeb($0.url) })?.url, LinkPreviewPage.isPublic(first) else { return nil }
        return first
    }

    /// The site's name as a card shows it: the address's host, without a leading `www.`.
    static func siteName(of url: URL) -> String {
        let host = url.host(percentEncoded: false) ?? url.absoluteString
        return host.lowercased().hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private static func isWeb(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return scheme == "http" || scheme == "https"
    }

    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)

    /// The links in the text, in the order written. The system's detector finds them, so an
    /// address without a scheme (`example.com`) counts and opens as `https`, and punctuation
    /// after a link is left out of it.
    static func links(in text: String) -> [MessageLink] {
        guard let detector, !text.isEmpty else { return [] }
        return detector.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
            guard let url = match.url, let scheme = url.scheme?.lowercased(), schemes.contains(scheme),
                  scheme != "hivee" || url.host == "invite",
                  let range = Range(match.range, in: text) else { return nil }
            return MessageLink(range: range, url: url)
        }
    }
}
