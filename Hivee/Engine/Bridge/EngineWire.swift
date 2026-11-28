import Foundation

nonisolated struct EngineProfile: Equatable, Sendable, Decodable {
    let userID: Int64
    let displayName: String
}

nonisolated struct EngineReply: Equatable, Sendable {
    let name: String
    /// Encoded payload preserves forward-compatible fields without sharing untyped dictionaries.
    let payload: Data

    func activeProfile() throws -> EngineProfile? {
        if name == "noActiveUser" { return nil }
        guard name == "activeUser",
              let root = try JSONSerialization.jsonObject(with: payload) as? [String: Any],
              let user = root["user"] as? [String: Any],
              let id = user["userId"] as? Int64,
              let profile = user["profile"] as? [String: Any],
              let name = profile["displayName"] as? String else { throw EngineFailure.unsupportedResponse }
        return EngineProfile(userID: id, displayName: name)
    }
}

nonisolated enum EngineFailure: Error, LocalizedError, Equatable {
    case unavailable, invalidJSON, unsupportedResponse, rejected, initialization, storage, keychain, invalidLink
    var errorDescription: String? {
        switch self {
        case .unavailable: "Messaging engine is not available."
        case .invalidJSON, .unsupportedResponse: "Messaging engine returned an unsupported response."
        case .rejected: "Messaging engine rejected the command."
        case .initialization: "Messaging database could not be initialized. Existing data was preserved."
        case .storage: "Messaging storage could not be opened."
        case .keychain: "Messaging database key could not be accessed."
        case .invalidLink: "The link is not a room invitation."
        }
    }
}

/// How the engine writes JSON, shared by the wires.
nonisolated enum EngineJSON {
    typealias Object = [String: Any]

    static func object(_ data: Data) throws -> Object? {
        try JSONSerialization.jsonObject(with: data) as? Object
    }

    /// A sum type as the engine writes it: a key naming the case next to the engine's `_owsf`
    /// marker, or a `type` field.
    static func tagged(_ value: Any?) -> (tag: String, body: Object)? {
        guard let object = value as? Object else { return nil }
        if let type = object["type"] as? String { return (type, object) }
        guard let tag = object.keys.first(where: { $0 != "_owsf" }) else { return nil }
        return (tag, object[tag] as? Object ?? [:])
    }
}

nonisolated enum EngineWire {
    static func decode(_ data: Data) throws -> EngineReply {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw EngineFailure.invalidJSON
        }
        if let result = root["result"] as? [String: Any],
           let name = result.keys.first(where: { $0 != "_owsf" }), let payload = result[name] {
            return EngineReply(name: name, payload: try JSONSerialization.data(withJSONObject: payload, options: .fragmentsAllowed))
        }
        if let outer = root["error"] as? [String: Any], let error = outer["error"] as? [String: Any],
           let type = error["errorType"] as? [String: Any], type["noActiveUser"] != nil {
            return EngineReply(name: "noActiveUser", payload: Data("{}".utf8))
        }
        throw EngineFailure.rejected
    }

    static func validateMigration(_ data: Data) throws {
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any], object["ok"] != nil else {
            throw EngineFailure.initialization
        }
    }

    static func createProfileCommand(nickname: String) throws -> String {
        let profile: [String: Any] = ["profile": ["displayName": nickname, "fullName": ""], "pastTimestamp": false]
        let data = try JSONSerialization.data(withJSONObject: profile, options: [.sortedKeys])
        return "/_create user " + String(decoding: data, as: UTF8.self)
    }

    static func filePathsCommand(files: String, temporary: String, assets: String) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: ["appFilesFolder": files, "appTempFolder": temporary, "appAssetsFolder": assets])
        return "/set file paths " + String(decoding: data, as: UTF8.self)
    }
}
