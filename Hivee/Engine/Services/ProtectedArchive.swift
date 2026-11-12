#if os(iOS)
import Foundation

/// A small protected JSON file. Unreadable contents are backed up before they are ever
/// overwritten; if that backup fails, saving stays off for this launch rather than losing data.
/// The folder is excluded from device backups, like the engine's storage, so a restore never
/// brings rooms back without the profile they belong to.
@MainActor
final class ProtectedArchive {
    private let url: URL
    private var canOverwrite = true
    private let writes = DispatchQueue(label: "Hivee.ProtectedArchive", qos: .utility)

    init(name: String) {
        url = URL.applicationSupportDirectory.appending(path: "Hivee/\(name).json")
        // Existing installs: exclude the folder now, even if nothing is saved this launch.
        let folder = url.deletingLastPathComponent()
        writes.async { Self.excludeFromBackup(folder) }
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

    /// Encodes a snapshot now and writes it on a serial background queue, so saving never
    /// blocks the UI. Writes land in call order; `completion` runs on the main actor with
    /// whether that snapshot reached disk.
    func save<Record: Encodable>(_ records: [Record], completion: @escaping @MainActor (Bool) -> Void) {
        guard canOverwrite, let data = try? JSONEncoder().encode(records) else {
            completion(false)
            return
        }
        let url = url
        writes.async {
            let saved = Self.write(data, to: url)
            DispatchQueue.main.async { MainActor.assumeIsolated { completion(saved) } }
        }
    }

    private nonisolated static func write(_ data: Data, to url: URL) -> Bool {
        do {
            let folder = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            excludeFromBackup(folder)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch {
            return false
        }
    }

    /// Best effort: a failure here never blocks saving; the next save tries again.
    private nonisolated static func excludeFromBackup(_ folder: URL) {
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        var folder = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? folder.setResourceValues(values)
    }
}
#endif
