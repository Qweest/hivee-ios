#if os(iOS)
import Foundation

/// Serial executor owns every controller operation, including bounded event polling.
actor EngineWorker {
    private var controller: hivee_chat_ctrl?
    private var storeOpen = false
    private var messagingStarted = false
    private var pathsConfigured = false

    func initialize() throws -> EngineProfile? {
        if controller == nil {
            hivee_haskell_init()
            let storage = try EngineStorage()
            var path = Array(storage.prefix.path.utf8CString)
            var key = Array(try storage.databaseKey().utf8CString)
            var confirmation = Array("yesUp".utf8CString)
            let result = chat_migrate_init_key(&path, &key, 1, &confirmation, 0, &controller)
            try EngineWire.validateMigration(consume(result))
            guard controller != nil else { throw EngineFailure.initialization }
            storeOpen = true
        } else if !storeOpen {
            try checkStoreResult(chat_reopen_store(controller))
            storeOpen = true
        }
        if !pathsConfigured {
            let storage = try EngineStorage()
            _ = try send(EngineWire.filePathsCommand(files: storage.files.path, temporary: storage.temporary.path, assets: storage.assets.path))
            pathsConfigured = true
            EngineStorage.removeEmptyFileFolders()
        }
        return try send("/u").activeProfile()
    }

    func activate() throws -> EngineProfile? {
        var profile = try initialize()
        if profile == nil {
            let nickname = "Hivee" + UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(10)
            _ = try send(EngineWire.createProfileCommand(nickname: nickname))
            profile = try send("/u").activeProfile()
            guard profile != nil else { throw EngineFailure.unsupportedResponse }
        }
        if profile != nil {
            if !messagingStarted {
                let reply = try send("/_start main=on snd_files=off")
                guard ["chatStarted", "chatRunning"].contains(reply.name) else { throw EngineFailure.unsupportedResponse }
                messagingStarted = true
            }
            _ = try send("/_app activate restore=on")
        }
        return profile
    }

    /// Closes the store even when the engine refuses to suspend, so the database can still be
    /// handed over; the refusal is thrown afterwards.
    func suspend() throws {
        guard let controller, storeOpen else { return }
        let suspended = Result { if messagingStarted { _ = try send("/_app suspend 0") } }
        try checkStoreResult(chat_close_store(controller))
        storeOpen = false
        try suspended.get()
    }

    var isStoreOpen: Bool { storeOpen }

    func send(_ command: String) throws -> EngineReply {
        guard let controller, storeOpen else { throw EngineFailure.unavailable }
        var text = Array(command.utf8CString)
        return try EngineWire.decode(consume(chat_send_cmd_retry(controller, &text, 0)))
    }

    func poll() throws -> EngineReply? {
        guard let controller, storeOpen, messagingStarted else { return nil }
        guard let pointer = chat_recv_msg_wait(controller, 100_000) else { return nil }
        let data = try consume(pointer)
        guard !data.isEmpty else { return nil }
        return try EngineWire.decode(data)
    }

    private func consume(_ pointer: UnsafeMutablePointer<CChar>?) throws -> Data {
        guard let pointer else { throw EngineFailure.unsupportedResponse }
        defer { free(pointer) }
        return Data(bytes: pointer, count: strlen(pointer))
    }

    private func checkStoreResult(_ pointer: UnsafeMutablePointer<CChar>?) throws {
        guard try consume(pointer).isEmpty else { throw EngineFailure.storage }
    }
}
#endif
