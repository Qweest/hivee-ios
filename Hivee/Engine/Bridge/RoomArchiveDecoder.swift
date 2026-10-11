import Foundation

/// Decode appearance records independently; broken entries never hide valid rooms.
nonisolated enum RoomArchiveDecoder {
    static func decode<Record: Decodable>(_ type: Record.Type, from data: Data,
                                          identity: (Record) -> UUID) throws -> [Record] {
        guard let entries = try JSONSerialization.jsonObject(with: data) as? [Any] else {
            throw EngineFailure.invalidJSON
        }
        let decoder = JSONDecoder()
        var seen = Set<UUID>()
        return entries.compactMap { entry in
            guard let encoded = try? JSONSerialization.data(withJSONObject: entry, options: .fragmentsAllowed),
                  let record = try? decoder.decode(type, from: encoded), seen.insert(identity(record)).inserted else { return nil }
            return record
        }
    }
}
