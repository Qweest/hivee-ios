import Foundation

/// What a web page says about itself for a preview: read from the start of its HTML, as text,
/// without running or loading anything in it.
nonisolated struct LinkPreviewPage: Equatable, Sendable {
    /// The page's title, tidied; empty if it has none.
    var title = ""
    /// Its picture's address as the page writes it, which may be relative to the page's own.
    var image: String?

    /// The longest title kept; a longer one is cut at a word and ends with an ellipsis.
    static let maxTitleLength = 140

    /// The title from `og:title`, else `twitter:title`, else the `<title>` element; the picture
    /// from `og:image`, else `twitter:image`. Only the part before `</head>` is read, when there
    /// is one.
    static func parse(_ html: String) -> LinkPreviewPage {
        var head = html
        if let end = html.range(of: "</head", options: .caseInsensitive) { head = String(html[..<end.lowerBound]) }
        var named: [String: String] = [:]
        for tag in captures(metaTag, in: head) {
            var attributes: [String: String] = [:]
            for attribute in captures(metaAttribute, in: tag[0]) {
                let value = attribute[2].isEmpty ? (attribute[3].isEmpty ? attribute[4] : attribute[3]) : attribute[2]
                attributes[attribute[1].lowercased()] = value
            }
            guard let name = (attributes["property"] ?? attributes["name"])?.lowercased(),
                  let content = attributes["content"], named[name] == nil else { continue }
            named[name] = content
        }
        let written = captures(titleElement, in: head).first?[1]
        let title = [named["og:title"], named["twitter:title"], written].lazy
            .compactMap { $0.map(tidy) }.first { !$0.isEmpty } ?? ""
        let image = [named["og:image"], named["og:image:secure_url"], named["twitter:image"], named["twitter:image:src"]].lazy
            .compactMap { $0.map { decodeEntities($0).trimmingCharacters(in: .whitespacesAndNewlines) } }
            .first { !$0.isEmpty }
        return LinkPreviewPage(title: title, image: image)
    }

    /// Whether an address may be asked for a preview: `https`, on a host named like a public
    /// site. A numeric address, `localhost`, a `.local` name or a name without a dot is this
    /// device or its own network, which a message's link never makes the app contact.
    static func isPublic(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host(percentEncoded: false)?.lowercased(),
              !host.contains(":") else { return false }
        let labels = host.split(separator: ".", omittingEmptySubsequences: true)
        guard labels.count > 1, let last = labels.last, !last.allSatisfy(\.isNumber), !last.hasPrefix("0x") else { return false }
        return last != "local" && last != "localhost"
    }

    /// The encoding the page names for itself in a `<meta>` tag, for a page whose server names none.
    static func declaredCharset(in html: String) -> String? {
        captures(metaCharset, in: html).first?[1]
    }

    private static let metaCharset = try! NSRegularExpression(
        pattern: "<meta\\b[^>]*?charset\\s*=\\s*[\"']?\\s*([A-Za-z0-9_.:-]+)", options: [.caseInsensitive])
    private static let metaTag = try! NSRegularExpression(pattern: "<meta\\b[^>]*>", options: [.caseInsensitive])
    private static let metaAttribute = try! NSRegularExpression(
        pattern: "([a-zA-Z:_-]+)\\s*=\\s*(?:\"([^\"]*)\"|'([^']*)'|([^\\s\"'>]+))")
    private static let titleElement = try! NSRegularExpression(
        pattern: "<title\\b[^>]*>(.*?)</title", options: [.caseInsensitive, .dotMatchesLineSeparators])

    /// Each match's groups as text, the whole match first; a group that took no part is empty.
    private static func captures(_ expression: NSRegularExpression, in text: String) -> [[String]] {
        expression.matches(in: text, range: NSRange(text.startIndex..., in: text)).map { match in
            (0..<match.numberOfRanges).map { Range(match.range(at: $0), in: text).map { String(text[$0]) } ?? "" }
        }
    }

    /// Entities decoded, tags and runs of white space taken out, and cut to `maxTitleLength`.
    private static func tidy(_ text: String) -> String {
        let plain = decodeEntities(text.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression))
        let words = plain.split(whereSeparator: { $0.isWhitespace || $0.isNewline })
        let joined = words.joined(separator: " ")
        guard joined.count > maxTitleLength else { return joined }
        var cut = ""
        for word in words {
            guard cut.count + word.count + 1 <= maxTitleLength - 1 else { break }
            cut += cut.isEmpty ? String(word) : " \(word)"
        }
        if cut.isEmpty { cut = String(joined.prefix(maxTitleLength - 1)) }
        return cut + "…"
    }

    private static let entity = try! NSRegularExpression(pattern: "&(#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,6}|[a-zA-Z]{2,8});")
    private static let namedEntities = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ",
                                        "ndash": "–", "mdash": "—", "hellip": "…", "laquo": "«", "raquo": "»",
                                        "lsquo": "‘", "rsquo": "’", "ldquo": "“", "rdquo": "”", "copy": "©", "reg": "®"]

    /// `&amp;`, `&#39;`, `&#x27;` and the like as the characters they stand for; unknown ones stay.
    static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = ""
        var rest = text.startIndex
        for match in entity.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let whole = Range(match.range, in: text), let inner = Range(match.range(at: 1), in: text) else { continue }
            let name = text[inner]
            let decoded: String?
            if name.hasPrefix("#x") || name.hasPrefix("#X") {
                decoded = UInt32(name.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
            } else if name.hasPrefix("#") {
                decoded = UInt32(name.dropFirst()).flatMap(Unicode.Scalar.init).map { String(Character($0)) }
            } else {
                decoded = namedEntities[String(name)]
            }
            guard let decoded else { continue }
            result += text[rest..<whole.lowerBound] + decoded
            rest = whole.upperBound
        }
        return result + text[rest...]
    }
}
