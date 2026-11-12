import Foundation

/// A one-time invitation the engine created for a single contact.
nonisolated struct EngineInvitation: Equatable, Sendable {
    let connectionID: Int64
    let fullLink: String
    let shortLink: String?

    /// The link to share: the engine's short link when it made one, as it encodes into a far
    /// smaller QR code.
    var preferredLink: String { shortLink ?? fullLink }
}

/// Commands and replies for one-to-one invitations.
nonisolated enum InviteWire {
    static func createCommand(userID: Int64) -> String {
        "/_connect \(userID) incognito=off"
    }

    static func invitation(_ reply: EngineReply) throws -> EngineInvitation {
        guard reply.name == "invitation",
              let root = try JSONSerialization.jsonObject(with: reply.payload) as? [String: Any],
              let connection = root["connection"] as? [String: Any],
              let id = connection["pccConnId"] as? Int64,
              let links = root["connLinkInvitation"] as? [String: Any],
              let full = links["connFullLink"] as? String, !full.isEmpty else {
            throw EngineFailure.unsupportedResponse
        }
        let short = (links["connShortLink"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return EngineInvitation(connectionID: id, fullLink: full, shortLink: short)
    }

    /// Deletes a pending invitation, so its link stops working.
    static func deleteCommand(connectionID: Int64) -> String {
        "/_delete :\(connectionID)"
    }

    static func validateDeletion(_ reply: EngineReply) throws {
        guard reply.name == "contactConnectionDeleted" else { throw EngineFailure.unsupportedResponse }
    }
}

/// Hivee's own invite link: `hivee://invite?link=<engine link, base64url>`. The engine link is
/// carried unchanged; the engine validates it when someone joins.
nonisolated enum InviteLink {
    static func shareURL(for engineLink: String) -> URL {
        var components = URLComponents()
        components.scheme = "hivee"
        components.host = "invite"
        components.queryItems = [URLQueryItem(name: "link", value: base64URL(Data(engineLink.utf8)))]
        return components.url!
    }

    /// The engine link inside a Hivee invite link, or nil if the URL is not one.
    static func engineLink(from url: URL) -> String? {
        guard url.scheme?.lowercased() == "hivee", url.host == "invite",
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.path.isEmpty,
              let items = components.queryItems, items.count == 1, items[0].name == "link",
              let value = items[0].value, let data = dataFromBase64URL(value),
              let link = String(data: data, encoding: .utf8), !link.isEmpty else { return nil }
        return link
    }

    /// URL-safe alphabet without padding, so the value needs no escaping in a query.
    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func dataFromBase64URL(_ value: String) -> Data? {
        guard value.allSatisfy({ $0.isLetter && $0.isASCII || $0.isNumber && $0.isASCII || $0 == "-" || $0 == "_" }) else {
            return nil
        }
        var base64 = value.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return Data(base64Encoded: base64)
    }
}
