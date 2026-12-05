#if os(iOS)
import Foundation

/// Reads what a page says about itself, for the preview a message written here is sent with. It
/// asks the site once for the page and once for its picture, over `https` only and never at an
/// address on this device or its own network, as an ordinary
/// request: no cookies or sign-ins are sent or kept, nothing is cached, nothing in the page is run,
/// and only the start of the page is read. The site still sees this device's address, as it would
/// if the link were opened.
nonisolated enum LinkPreviewFetcher {
    struct Fetched: Sendable {
        let title: String
        /// A small JPEG of the page's picture, sized to go inside a message.
        let image: Data?
    }

    /// The page and its picture together get this long; a page that hasn't answered by then gets no
    /// preview, and a picture that hasn't leaves the preview without one.
    static let timeout: Duration = .seconds(3)
    /// The page is read up to its `</head>` or this much, whichever comes first.
    static let maxPageBytes = 512 * 1024
    /// A larger picture is left out.
    static let maxImageBytes = 5 * 1024 * 1024
    /// What the site is told is asking: a browser, never the app's name.
    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 "
        + "(KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"

    /// The preview of the page, or nil if it has none that could be read in time.
    static func preview(of page: URL) async -> Fetched? {
        guard LinkPreviewPage.isPublic(page) else { return nil }
        let deadline = ContinuousClock.now + timeout
        let session = URLSession(configuration: configuration, delegate: SecureRedirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        guard let read = await before(deadline, { await readPage(page, in: session) }) else { return nil }
        var image: Data?
        if let address = read.page.image, let url = URL(string: address, relativeTo: read.url)?.absoluteURL,
           LinkPreviewPage.isPublic(url) {
            image = await before(deadline) { await readImage(url, in: session) }
        }
        guard !read.page.title.isEmpty || image != nil else { return nil }
        return Fetched(title: read.page.title, image: image)
    }

    private static var configuration: URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpAdditionalHeaders = ["User-Agent": userAgent]
        return configuration
    }

    /// The work's result, or nil once the deadline passes, when the work is cancelled.
    private static func before<T: Sendable>(_ deadline: ContinuousClock.Instant, _ work: @escaping @Sendable () async -> T?) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask { await work() }
            group.addTask {
                try? await Task.sleep(until: deadline, clock: .continuous)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    private static func readPage(_ url: URL, in session: URLSession) async -> (page: LinkPreviewPage, url: URL)? {
        var request = URLRequest(url: url)
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        guard let (bytes, response) = try? await session.bytes(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              ["text/html", "application/xhtml+xml"].contains(http.mimeType?.lowercased() ?? "") else { return nil }
        var data = Data()
        let end = Data("</head".utf8)
        do {
            for try await byte in bytes {
                data.append(byte)
                // `>` ends every tag, so the end of the head is looked for only then.
                if byte == UInt8(ascii: ">"), data.count >= 7,
                   data.suffix(7).dropLast().elementsEqual(end, by: { $0 | 0x20 == $1 }) { break }
                if data.count >= maxPageBytes { break }
            }
        } catch {
            // What arrived before the connection broke may still hold the title.
        }
        bytes.task.cancel()
        guard !data.isEmpty else { return nil }
        // The server's word on the encoding first, then the page's own `<meta>` tag (found by
        // reading the bytes as Latin-1, which never fails), then UTF-8.
        let named = http.textEncodingName ?? String(data: data, encoding: .isoLatin1).flatMap(LinkPreviewPage.declaredCharset(in:))
        let html = named.flatMap(encoding(named:)).flatMap { String(data: data, encoding: $0) } ?? String(decoding: data, as: UTF8.self)
        var page = LinkPreviewPage.parse(html)
        // A title that still didn't decode is left out rather than sent garbled.
        if page.title.contains("\u{FFFD}") { page.title = "" }
        return (page, http.url ?? url)
    }

    private static func encoding(named name: String) -> String.Encoding? {
        let encoding = CFStringConvertIANACharSetNameToEncoding(name as CFString)
        guard encoding != kCFStringEncodingInvalidId else { return nil }
        return String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(encoding))
    }

    private static func readImage(_ url: URL, in session: URLSession) async -> Data? {
        var request = URLRequest(url: url)
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        guard let (bytes, response) = try? await session.bytes(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              http.expectedContentLength <= Int64(maxImageBytes) else { return nil }
        var data = Data()
        if http.expectedContentLength > 0 { data.reserveCapacity(Int(http.expectedContentLength)) }
        do {
            for try await byte in bytes {
                data.append(byte)
                if data.count > maxImageBytes {
                    bytes.task.cancel()
                    return nil
                }
            }
        } catch {
            return nil
        }
        return PhotoCompression.preview(of: data)
    }
}

/// Follows a redirect only to another `https` address on a public site.
nonisolated private final class SecureRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(request.url.map(LinkPreviewPage.isPublic) == true ? request : nil)
    }
}
#endif
