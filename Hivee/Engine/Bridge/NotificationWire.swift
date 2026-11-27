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

    /// A token the server may still push to.
    var isWorking: Bool {
        switch self {
        case .new, .registered, .confirmed, .active: true
        case .expired, .invalid: false
        }
    }
}

/// The code the notification server pushes once to prove this device receives its pushes.
nonisolated struct PushVerification: Equatable, Sendable {
    let nonce: String
    let code: String
}

/// Commands and replies for registering this device with the notification server.
nonisolated enum NotificationWire {
    private typealias Object = [String: Any]

    /// Registers (or re-registers) the token for instant notifications. The engine keeps the
    /// token and its status, and repeats only what the server still needs.
    static func registerCommand(_ token: PushToken) -> String {
        "/_ntf register \(token.wire) INSTANT"
    }

    static func verifyCommand(_ token: PushToken, _ verification: PushVerification) -> String {
        "/_ntf verify \(token.wire) \(verification.nonce) \(verification.code)"
    }

    static let tokenCommand = "/_ntf get"

    /// The status returned by registering.
    static func status(_ reply: EngineReply) throws -> NotificationTokenStatus {
        guard reply.name == "ntfTokenStatus", let root = try object(reply.payload),
              let wire = root["status"] as? String, let status = NotificationTokenStatus(wire: wire) else {
            throw EngineFailure.unsupportedResponse
        }
        return status
    }

    /// The saved token's status and the notification server it is registered with.
    static func token(_ reply: EngineReply) throws -> (status: NotificationTokenStatus, server: String) {
        guard reply.name == "ntfToken", let root = try object(reply.payload),
              let wire = root["status"] as? String, let status = NotificationTokenStatus(wire: wire),
              let server = root["ntfServer"] as? String else {
            throw EngineFailure.unsupportedResponse
        }
        return (status, server)
    }

    static func validateVerification(_ reply: EngineReply) throws {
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

    /// The host part of a server address, the only part worth showing or logging.
    static func host(_ server: String) -> String {
        let afterAt = server.split(separator: "@", maxSplits: 1).last.map(String.init) ?? server
        return afterAt.split(separator: ",").first.map(String.init) ?? afterAt
    }

    /// Both values go into a space-separated command, so anything but one non-empty word is refused.
    private static func isWord(_ text: String) -> Bool {
        !text.isEmpty && !text.contains(where: \.isWhitespace)
    }

    private static func object(_ data: Data) throws -> Object? {
        try JSONSerialization.jsonObject(with: data) as? Object
    }
}
