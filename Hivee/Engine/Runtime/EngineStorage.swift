#if os(iOS)
import Foundation
import Security

/// Engine storage in the container shared with the notification extension, independent of room
/// appearance and other apps. The database key's keychain item lives in the app's own access group,
/// which the extension lists too, so both can read it.
nonisolated struct EngineStorage {
    let directory: URL
    let prefix: URL
    let files: URL
    let temporary: URL
    let assets: URL

    init() throws {
        directory = SharedContainer.engine
        prefix = directory.appending(path: "chat")
        files = directory.appending(path: "Files", directoryHint: .isDirectory)
        temporary = directory.appending(path: "Temporary", directoryHint: .isDirectory)
        assets = directory.appending(path: "Assets", directoryHint: .isDirectory)
        for folder in [directory, files, temporary, assets] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
            var url = folder
            var values = URLResourceValues(); values.isExcludedFromBackup = true
            try url.setResourceValues(values)
        }
    }

    /// The database key. Only the app may create one, for a brand-new database; the notification
    /// extension passes `create: false`.
    func databaseKey(create: Bool = true) throws -> String {
        let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "hivee.messaging.database", kSecAttrAccount as String: "primary"]
        var value: CFTypeRef?
        let status = SecItemCopyMatching((query.merging([kSecReturnData as String: true, kSecMatchLimit as String: kSecMatchLimitOne]) { _, new in new }) as CFDictionary, &value)
        if status == errSecSuccess, let data = value as? Data, let key = String(data: data, encoding: .utf8) { return key }
        guard status == errSecItemNotFound, create else { throw EngineFailure.keychain }
        // Never generate a replacement key for existing encrypted databases.
        guard !FileManager.default.fileExists(atPath: prefix.path + "_chat.db"),
              !FileManager.default.fileExists(atPath: prefix.path + "_agent.db") else { throw EngineFailure.keychain }
        var bytes = [UInt8](repeating: 0, count: 32)
        guard SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) == errSecSuccess else { throw EngineFailure.keychain }
        let key = Data(bytes).base64EncodedString()
        let entry = query.merging([kSecValueData as String: Data(key.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]) { _, new in new }
        guard SecItemAdd(entry as CFDictionary, nil) == errSecSuccess else { throw EngineFailure.keychain }
        return key
    }

    /// Each sent file is copied into a folder of its own in the files folder. The engine deletes a
    /// file but not its folder, so after deletions, and at launch, the empty folders are removed
    /// in the background. A folder made in the last minute is kept: a file may be being copied in.
    static func removeEmptyFileFolders() {
        Task.detached(priority: .utility) {
            guard let files = try? EngineStorage().files,
                  let folders = try? FileManager.default.contentsOfDirectory(
                    at: files, includingPropertiesForKeys: [.isDirectoryKey, .creationDateKey]) else { return }
            let recent = Date.now.addingTimeInterval(-60)
            for folder in folders {
                guard let values = try? folder.resourceValues(forKeys: [.isDirectoryKey, .creationDateKey]),
                      values.isDirectory == true, (values.creationDate ?? .distantPast) < recent,
                      (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.isEmpty == true else { continue }
                try? FileManager.default.removeItem(at: folder)
            }
        }
    }
}
#endif
