#if os(iOS)
import Foundation

/// A small protected JSON file. Unreadable contents are backed up before they are ever
/// overwritten; if that backup fails, saving stays off for this launch rather than losing data.
@MainActor
final class ProtectedArchive {
    private let url: URL
    private var canOverwrite = true

    init(name: String) {
        url = URL.applicationSupportDirectory.appending(path: "Hivee/\(name).json")
    }

    func load<Record: Codable>(_ type: Record.Type, identity: (Record) -> UUID) -> [Record] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        do {
            return try RoomArchiveDecoder.decode(type, from: Data(contentsOf: url), identity: identity)
        } catch {
            let backup = url.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970)).json")
            canOverwrite = (try? FileManager.default.copyItem(at: url, to: backup)) != nil
            return []
        }
    }

    /// Returns whether the records reached disk.
    @discardableResult
    func save<Record: Encodable>(_ records: [Record]) -> Bool {
        guard canOverwrite else { return false }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(records).write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch {
            return false
        }
    }
}
#endif
