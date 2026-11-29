import Foundation

/// The Apple push environment a device token belongs to. The notification server sends to the
/// matching Apple host, so a development token sent as production (or the reverse) never arrives.
nonisolated enum PushEnvironment: String, Equatable, Sendable {
    case development = "apns_dev"
    case production = "apns_prod"
}

/// This device's Apple push token, as the engine names it in commands.
nonisolated struct PushToken: Equatable, Sendable {
    let environment: PushEnvironment
    let hex: String

    init(environment: PushEnvironment, deviceToken: Data) {
        self.environment = environment
        hex = deviceToken.map { String(format: "%02x", $0) }.joined()
    }

    init(environment: PushEnvironment, hex: String) {
        self.environment = environment
        self.hex = hex
    }

    var wire: String { "\(environment.rawValue) \(hex)" }
}

/// Where the notification server is with this device's token.
nonisolated enum NotificationTokenStatus: Equatable, Sendable {
    /// Sent to the server, waiting for its verification push.
    case registered
    /// The verification code arrived and is being confirmed.
    case confirmed
    /// The server pushes to this device.
    case active
    case new, expired
    /// Apple or the server refused the token; `reason` is the server's word for why, if any.
    case invalid(reason: String?)

    init?(wire: String) {
        switch wire {
        case "NEW": self = .new
        case "REGISTERED": self = .registered
        case "CONFIRMED": self = .confirmed
        case "ACTIVE": self = .active
        case "EXPIRED": self = .expired
        case "INVALID": self = .invalid(reason: nil)
        default:
            guard wire.hasPrefix("INVALID,") else { return nil }
            self = .invalid(reason: String(wire.dropFirst("INVALID,".count)))
        }
    }

}

/// The code the notification server pushes once to prove this device receives its pushes.
nonisolated struct PushVerification: Equatable, Sendable {
    let nonce: String
    let code: String
}

/// What a relay answered for one connection's expected message.
nonisolated enum FetchResult: Equatable, Sendable {
    /// A message is coming, as events: the oldest one waiting, which may be older than the one
    /// the push was for. Its id, if the relay gave one.
    case message(id: String?)
    /// The queue was empty: this device already received the message.
    case empty
    /// The relay or network failed; the message is still waiting there.
    case failed
}

/// One connection a message push points at, as the engine decrypts it.
nonisolated struct PushConnection: Equatable, Sendable {
    /// The contact behind the connection; nil for anything that isn't a one-to-one contact.
    let contactID: Int64?
    let agentConnectionID: String
    let queueID: Int64
    /// The message the push was sent for. Nil when the push couldn't be decoded.
    let expected: ExpectedMessage?

    /// The message's id and the relay's timestamp, kept exactly as the engine wrote it so it can
    /// go back into a command.
    struct ExpectedMessage: Equatable, Sendable {
        let messageID: String
        let timestamp: String
    }
}

/// A saved room as far as a notification needs it.
nonisolated struct NotificationRoom: Equatable, Sendable, Decodable {
    let id: UUID
    let name: String
    let emoji: String
    let contactID: Int64?
    /// The pending connection the contact grew from, which keeps the same id.
    var connectionID: Int64? = nil

    private enum Keys: String, CodingKey { case room, connection, id, name, emoji, contactID, connectionID }

    init(id: UUID, name: String, emoji: String, contactID: Int64?, connectionID: Int64? = nil) {
        self.id = id; self.name = name; self.emoji = emoji; self.contactID = contactID; self.connectionID = connectionID
    }

    init(from decoder: Decoder) throws {
        let record = try decoder.container(keyedBy: Keys.self)
        let room = try record.nestedContainer(keyedBy: Keys.self, forKey: .room)
        id = try room.decode(UUID.self, forKey: .id)
        name = try room.decode(String.self, forKey: .name)
        emoji = try room.decode(String.self, forKey: .emoji)
        let connection = try? record.nestedContainer(keyedBy: Keys.self, forKey: .connection)
        contactID = try? connection?.decodeIfPresent(Int64.self, forKey: .contactID)
        connectionID = try? connection?.decodeIfPresent(Int64.self, forKey: .connectionID)
    }
}

/// Commands and replies for registering this device with the notification server, and for the
/// notification extension reading the message a push points at.
nonisolated enum NotificationWire {
    private typealias Object = EngineJSON.Object

    /// Registers (or re-registers) the token for instant notifications. The engine keeps the
    /// token and its status, and repeats only what the server still needs.
    static func registerCommand(_ token: PushToken) -> String {
        "/_ntf register \(token.wire) INSTANT"
    }

    static func verifyCommand(_ token: PushToken, _ verification: PushVerification) -> String {
        "/_ntf verify \(token.wire) \(verification.nonce) \(verification.code)"
    }

    static let tokenCommand = "/_ntf get"

    /// Keys the notification extension writes into a notification's `userInfo` for the app: the
    /// room to open on a tap, and a mark on notifications delivered only to be removed again.
    static let roomIDKey = "roomID"
    static let seenKey = "seen"
    /// The engine ids of the messages a notification shows, so it can go when they are deleted.
    static let itemIDsKey = "itemIDs"

    /// Forgets the token here and on the notification server, which then stops pushing to this device.
    static func deleteCommand(_ token: PushToken) -> String {
        "/_ntf delete \(token.wire)"
    }


    /// The status returned by registering.
    static func status(_ reply: EngineReply) throws -> NotificationTokenStatus {
        guard reply.name == "ntfTokenStatus", let root = try EngineJSON.object(reply.payload),
              let wire = root["status"] as? String, let status = NotificationTokenStatus(wire: wire) else {
            throw EngineFailure.unsupportedResponse
        }
        return status
    }

    /// The saved token, its status and the notification server it is registered with. The token
    /// is written as `{"pushProvider":"apns_dev","token":"<hex>"}`.
    static func token(_ reply: EngineReply) throws -> (token: PushToken?, status: NotificationTokenStatus, server: String) {
        guard reply.name == "ntfToken", let root = try EngineJSON.object(reply.payload),
              let wire = root["status"] as? String, let status = NotificationTokenStatus(wire: wire),
              let server = root["ntfServer"] as? String else {
            throw EngineFailure.unsupportedResponse
        }
        var token: PushToken?
        if let saved = root["token"] as? Object, let provider = saved["pushProvider"] as? String,
           let environment = PushEnvironment(rawValue: provider), let hex = saved["token"] as? String,
           !hex.isEmpty, hex.allSatisfy(\.isHexDigit) {
            token = PushToken(environment: environment, hex: hex.lowercased())
        }
        return (token, status, server)
    }

    /// The plain acknowledgement of verifying or deleting a token.
    static func validateOK(_ reply: EngineReply) throws {
        guard reply.name == "cmdOk" else { throw EngineFailure.unsupportedResponse }
    }

    /// The verification code in a push from the notification server, if the push carries one.
    /// It arrives as `{"aps":{"content-available":1},"notificationData":{"nonce":…,"verification":…}}`.
    static func verification(_ userInfo: [AnyHashable: Any]) -> PushVerification? {
        guard let data = userInfo["notificationData"] as? [AnyHashable: Any],
              let nonce = data["nonce"] as? String, let code = data["verification"] as? String,
              isWord(nonce), isWord(code) else { return nil }
        return PushVerification(nonce: nonce, code: code)
    }

    // MARK: Reading a message push

    /// The encrypted pointer in a message push, if the push carries one: its nonce and the
    /// encrypted connection list, as `notificationData.nonce` and `notificationData.message`.
    static func pointer(_ userInfo: [AnyHashable: Any]) -> (nonce: String, message: String)? {
        guard let data = userInfo["notificationData"] as? [AnyHashable: Any],
              let nonce = data["nonce"] as? String, let message = data["message"] as? String,
              isWord(nonce), isWord(message) else { return nil }
        return (nonce, message)
    }

    /// Starts the engine without subscribing to every connection, as a notification extension does.
    static let extensionStartCommand = "/_start main=off snd_files=off"
    /// Reopens a suspended engine in the extension without restoring the app's subscriptions.
    static let extensionActivateCommand = "/_app activate restore=off"

    static func connectionsCommand(nonce: String, message: String) -> String {
        "/_ntf conns \(nonce) \(message)"
    }

    /// The connections the push points at.
    static func connections(_ reply: EngineReply) throws -> [PushConnection] {
        guard reply.name == "ntfConns", let root = try EngineJSON.object(reply.payload),
              let list = root["ntfConns"] as? [Object] else { throw EngineFailure.unsupportedResponse }
        return list.compactMap { entry in
            guard let connection = entry["agentConnId"] as? String, isWord(connection),
                  let queue = entry["agentDbQueueId"] as? Int64 else { return nil }
            var expected: PushConnection.ExpectedMessage?
            if let message = entry["expectedMsg_"] as? Object, let id = message["msgId"] as? String,
               let timestamp = message["msgTs"] as? String, isWord(id), isWord(timestamp) {
                expected = .init(messageID: id, timestamp: timestamp)
            }
            return PushConnection(contactID: contactID(entry["connEntity"]), agentConnectionID: connection,
                                  queueID: queue, expected: expected)
        }
    }

    /// Asks the relays for the expected message of each connection. Its content arrives as events.
    static func fetchCommand(_ connections: [PushConnection]) -> String? {
        let requests = connections.compactMap { connection in
            connection.expected.map { "\(connection.agentConnectionID):\(connection.queueID):\($0.timestamp)" }
        }
        return requests.isEmpty ? nil : "/_ntf conn messages " + requests.joined(separator: ",")
    }

    /// For each requested connection in order, what its relay answered: `info` with `ntfMsgInfo`
    /// (a message is coming), `info` without it (the queue was empty), or `error` (it failed).
    static func fetched(_ reply: EngineReply) throws -> [FetchResult] {
        guard reply.name == "connNtfMessages", let root = try EngineJSON.object(reply.payload),
              let list = root["receivedMsgs"] as? [Any] else { throw EngineFailure.unsupportedResponse }
        return list.map { entry in
            guard let info = EngineJSON.tagged(entry), info.tag == "info" else { return .failed }
            guard let message = info.body["ntfMsgInfo"] as? Object else { return .empty }
            return .message(id: message["msgId"] as? String)
        }
    }

    /// The id of the message the engine finished, from its `ntfMessage` event.
    static func processed(_ event: EngineReply) -> String? {
        guard event.name == "ntfMessage", let root = try? EngineJSON.object(event.payload),
              let message = root["ntfMessage"] as? Object else { return nil }
        return message["msgId"] as? String
    }

    /// The room a contact belongs to, from the saved rooms file. Broken records are skipped.
    static func room(contactID: Int64, in rooms: Data) -> NotificationRoom? {
        let records = (try? RoomArchiveDecoder.decode(NotificationRoom.self, from: rooms) { $0.id }) ?? []
        // The contact keeps its pending connection's id, so a room saved before the app saw the
        // contact is found by its connection.
        return records.first { $0.contactID == contactID } ?? records.first { $0.connectionID == contactID }
    }

    /// The text a notification shows for a message: its own text, or what kind of message it is.
    static func preview(_ message: EngineMessage) -> String {
        let text = message.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { return text }
        if message.voiceDuration != nil { return String(localized: "Voice message") }
        switch message.media?.kind {
        case .photo: return String(localized: "Photo")
        case .video: return String(localized: "Video")
        case nil: return message.file?.name ?? String(localized: "New message")
        }
    }

    /// The contact of a connection entity, written as `{"rcvDirectMsgConnection":{"contact":{…}}}`.
    private static func contactID(_ entity: Any?) -> Int64? {
        guard let entity = EngineJSON.tagged(entity), entity.tag == "rcvDirectMsgConnection" else { return nil }
        return (entity.body["contact"] as? Object)?["contactId"] as? Int64
    }


    /// The host part of a server address, the only part worth showing or logging.
    static func host(_ server: String) -> String {
        let afterAt = server.split(separator: "@", maxSplits: 1).last.map(String.init) ?? server
        return afterAt.split(separator: ",").first.map(String.init) ?? afterAt
    }

    /// Both values go into a space-separated command, so anything but one non-empty word is refused.
    private static func isWord(_ text: String) -> Bool {
        !text.isEmpty && !text.contains(where: \.isWhitespace)
    }

}
