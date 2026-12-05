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
