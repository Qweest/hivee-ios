#if os(iOS)
import Foundation
import OSLog

/// The App Group container Hivee shares with its notification extension, so both can open the
/// engine's database and the saved rooms. Each folder is resolved once per launch.
nonisolated enum SharedContainer {
    static let groupIdentifier = "group.com.midnightcat.hivee"

    /// The engine's database and its files.
    static let engine = folder("MessagingEngine")
    /// The saved rooms.
    static let rooms = folder("Hivee")
    /// The saved rooms file, which the notification extension reads for room names and emojis.
    static let savedRooms = rooms.appending(path: "rooms.json")
    /// Defaults shared with the notification extension.
    static let defaults = UserDefaults(suiteName: groupIdentifier)

    /// A folder in the shared container. A folder of the same name that an earlier build left in
    /// the app's own Application Support is moved in first. If the shared container is missing
    /// or the move fails, the old folder stays in use, so nothing is lost or replaced by an
    /// empty one; the next launch tries again.
    private static func folder(_ name: String) -> URL {
        let old = URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupIdentifier) else {
            logger.error("Shared container unavailable; \(name, privacy: .public) stays in app storage")
            return old
        }
        let shared = container.appending(path: name, directoryHint: .isDirectory)
        let manager = FileManager.default
        guard !manager.fileExists(atPath: shared.path), manager.fileExists(atPath: old.path) else { return shared }
        do {
            try manager.moveItem(at: old, to: shared)
            logger.info("Moved \(name, privacy: .public) to the shared container")
            return shared
        } catch {
            logger.error("Moving \(name, privacy: .public) to the shared container failed: \(error.localizedDescription, privacy: .public)")
            return old
        }
    }

    private static let logger = Logger(subsystem: "Hivee", category: "Storage")
}
#endif
