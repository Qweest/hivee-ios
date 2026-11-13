import Foundation

/// A contact as far as rooms need it: which connection it grew from, whether it is ready, and
/// whether the other person deleted it.
nonisolated struct EngineContact: Equatable, Sendable {
    let contactID: Int64
    /// The same id as the pending connection the contact grew from.
    let connectionID: Int64
    let isReady: Bool
    var isDeletedByContact = false
}

/// What joining a link would do, according to the engine.
nonisolated enum JoinPlan: Equatable, Sendable {
    case connect(fullLink: String, shortLink: String?)
    /// The link is one of this device's own invitations.
    case ownLink
    /// This device already has a contact, or a pending join, for the link.
    case known(contactID: Int64?)
}

/// Commands, replies and events for joining invitations and following connections.
nonisolated enum ConnectionWire {
    private typealias Object = [String: Any]

    /// Short links must be resolved before joining; full invitation links can be joined directly.
    static func needsPlan(_ link: String) -> Bool { !link.hasPrefix("simplex:/invitation#") }

    static func planCommand(userID: Int64, link: String) -> String {
        "/_connect plan \(userID) \(link)"
    }

    static func plan(_ reply: EngineReply) throws -> JoinPlan {
        guard reply.name == "connectionPlan", let root = try object(reply.payload),
              let links = root["connLink"] as? Object, let full = links["connFullLink"] as? String,
              let plan = ((root["connectionPlan"] as? Object)?["invitationLink"] as? Object)?["invitationLinkPlan"] as? Object,
              !needsPlan(full) else {
            // Contact addresses and group links are not room invitations.
            throw EngineFailure.invalidLink
        }
        if plan["ownLink"] != nil { return .ownLink }
        if let known = plan["known"] as? Object {
            return .known(contactID: (known["contact"] as? Object)?["contactId"] as? Int64)
        }
        if plan["connecting"] != nil { return .known(contactID: nil) }
        let short = (links["connShortLink"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return .connect(fullLink: full, shortLink: short)
    }

    static func connectCommand(userID: Int64, fullLink: String, shortLink: String?) -> String {
        "/_connect \(userID) incognito=off \(fullLink)" + (shortLink.map { " \($0)" } ?? "")
    }

    /// The pending connection created by joining.
    static func joinedConnectionID(_ reply: EngineReply) throws -> Int64 {
        guard ["sentConfirmation", "sentInvitation"].contains(reply.name), let root = try object(reply.payload),
              let id = (root["connection"] as? Object)?["pccConnId"] as? Int64 else {
            throw EngineFailure.unsupportedResponse
        }
        return id
    }

    static func contact(_ object: [String: Any]) -> EngineContact? {
        guard let id = object["contactId"] as? Int64, let connection = object["activeConn"] as? Object,
              let connectionID = connection["connId"] as? Int64 else { return nil }
        // Statuses arrive as plain strings or as single-key objects depending on the encoder.
        let status = connection["connStatus"] as? String
            ?? (connection["connStatus"] as? Object)?.keys.first { $0 != "_owsf" }
        let contactStatus = object["contactStatus"] as? String
        let ready = ["ready", "sndReady", "snd-ready"].contains(status ?? "") && contactStatus == "active"
        // The engine marks the contact deleted when the other side deletes it, and keeps it.
        return EngineContact(contactID: id, connectionID: connectionID, isReady: ready,
                             isDeletedByContact: contactStatus == "deleted")
    }

    /// The contact an event is about, for the given profile, if any.
    static func contact(in event: EngineReply, userID: Int64) -> EngineContact? {
        guard let root = try? object(event.payload),
              (root["user"] as? Object)?["userId"] as? Int64 == userID,
              let object = root["contact"] as? Object, let contact = contact(object) else { return nil }
        var result = contact
        // The engine's own events are final even if the status lags behind.
        if event.name == "contactConnected" && !contact.isDeletedByContact { result = EngineContact(
            contactID: contact.contactID, connectionID: contact.connectionID, isReady: true) }
        if event.name == "contactDeletedByContact" { result.isDeletedByContact = true }
        return result
    }

    /// Events after which the current state of connections is worth re-reading.
    static let connectionEvents: Set<String> = ["contactConnecting", "contactConnected", "contactSndReady",
                                                "contactDeletedByContact"]

    static func chatsCommand(userID: Int64) -> String {
        "/_get chats \(userID) pcc=on"
    }

    static func contacts(inChats reply: EngineReply) throws -> [EngineContact] {
        guard reply.name == "apiChats", let chats = try object(reply.payload)?["chats"] as? [Object] else {
            throw EngineFailure.unsupportedResponse
        }
        return chats.compactMap { chat in
            (((chat["chatInfo"] as? Object)?["direct"] as? Object)?["contact"] as? Object).flatMap(contact)
        }
    }

    /// Deletes a contact entirely. With `notify`, the engine tells the other side, but only
    /// once the connection is ready and active.
    static func deleteContactCommand(contactID: Int64, notify: Bool) -> String {
        "/_delete @\(contactID) full notify=\(notify ? "on" : "off")"
    }

    static func validateContactDeletion(_ reply: EngineReply) throws {
        guard reply.name == "contactDeleted" else { throw EngineFailure.unsupportedResponse }
    }

    private static func object(_ data: Data) throws -> Object? {
        try JSONSerialization.jsonObject(with: data) as? Object
    }
}
