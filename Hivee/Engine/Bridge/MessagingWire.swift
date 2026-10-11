import Foundation

nonisolated struct EngineConnection: Codable, Equatable, Sendable {
    let connectionID: Int64
    let agentID: String
    var fullLink: String?
    var shortLink: String? = nil
}

nonisolated struct EngineContact: Equatable, Sendable {
    let contactID: Int64
    let connection: EngineConnection
    let ready: Bool
}

nonisolated struct EngineTextItem: Equatable, Sendable {
    let itemID: Int64
    let outgoing: Bool
    let text: String
    let timestamp: Date
    let storedAt: Date
}

/// Small protocol boundary: only the fields Hivee currently needs.
nonisolated enum MessagingWire {
    typealias Object = [String: Any]
    static func object(_ reply: EngineReply) throws -> Object {
        guard let object = try JSONSerialization.jsonObject(with: reply.payload) as? Object else {
            throw EngineFailure.unsupportedResponse
        }
        return object
    }
    static func json(_ object: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
    }
    static func createProfileCommand(nickname: String) throws -> String {
        "/_create user " + (try json(["profile": ["displayName": nickname, "fullName": ""], "pastTimestamp": false]))
    }
    static func sendCommand(text: String, contactID: Int64) throws -> String {
        "/_send @\(contactID) live=off ttl=default sign=off json " + (try json([["msgContent": ["type": "text", "text": text], "mentions": [:]]]))
    }
    static func pending(_ object: Object) -> EngineConnection? {
        guard let id = object["pccConnId"] as? Int64, let agent = object["pccAgentConnId"] as? String else { return nil }
        return EngineConnection(connectionID: id, agentID: agent,
            fullLink: (object["connLinkInv"] as? Object)?["connFullLink"] as? String,
            shortLink: (object["connLinkInv"] as? Object)?["connShortLink"] as? String)
    }
    static func invitation(_ reply: EngineReply) throws -> EngineConnection {
        let p = try object(reply)
        guard reply.name == "invitation", let c = p["connection"] as? Object, var result = pending(c),
              let links = p["connLinkInvitation"] as? Object, let full = links["connFullLink"] as? String else {
            throw EngineFailure.unsupportedResponse
        }
        result.fullLink = full
        result.shortLink = links["connShortLink"] as? String
        return result
    }
    static func contact(_ object: Object) -> EngineContact? {
        guard let id = object["contactId"] as? Int64, let connection = object["activeConn"] as? Object,
              let connID = connection["connId"] as? Int64, let agent = connection["agentConnId"] as? String else { return nil }
        let status = connection["connStatus"] as? String
            ?? (connection["connStatus"] as? Object)?.keys.first(where: { $0 != "_owsf" })
        return EngineContact(contactID: id, connection: EngineConnection(connectionID: connID, agentID: agent),
            ready: ["ready", "sndReady", "snd-ready"].contains(status ?? "") && object["contactStatus"] as? String == "active")
    }
    static func date(_ value: Any?) -> Date? {
        guard let string = value as? String else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: string) ?? ISO8601DateFormatter().date(from: string)
    }
    static func message(_ item: Object) -> EngineTextItem? {
        guard let meta = item["meta"] as? Object, let id = meta["itemId"] as? Int64,
              meta["itemDeleted"] == nil || meta["itemDeleted"] is NSNull,
              let content = item["content"] as? Object else { return nil }
        let outgoing = content["sndMsgContent"] != nil
        guard let body = (content["sndMsgContent"] ?? content["rcvMsgContent"]) as? Object,
              let msg = body["msgContent"] as? Object, msg["type"] as? String == "text",
              let text = msg["text"] as? String, let timestamp = date(meta["itemTs"]),
              let stored = date(meta["createdAt"]) else { return nil }
        return EngineTextItem(itemID: id, outgoing: outgoing, text: text, timestamp: timestamp, storedAt: stored)
    }
}

/// App launch link wraps an engine one-time invitation; prefer short links for system handoff.
nonisolated enum InvitationLink {
    static func engineLink(from url: URL) throws -> String {
        guard url.scheme?.lowercased() == "hivee", url.host == "invite",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              items.count == 1, items[0].name == "link", let link = items[0].value,
              link.count <= 32_768, !link.contains(where: { $0.isWhitespace }),
              isInvitation(link) else {
            throw EngineFailure.invalidInvitation
        }
        return link
    }
    static func isInvitation(_ link: String) -> Bool {
        guard let url = URL(string: link), let fragment = url.fragment, !fragment.isEmpty else { return false }
        if url.scheme == "simplex" { return url.path == "/invitation" || url.path == "/i" }
        return url.scheme == "https" && url.host != nil && url.path == "/i"
    }
    static func shareURL(for fullLink: String) -> String {
        var url = URLComponents(); url.scheme = "hivee"; url.host = "invite"
        url.queryItems = [URLQueryItem(name: "link", value: fullLink)]
        return url.string!
    }
}
