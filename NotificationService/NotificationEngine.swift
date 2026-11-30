import Foundation
import OSLog

/// The extension's own engine session. It opens the shared database only while the app's engine is
/// suspended, starts without subscribing to every connection, fetches the one message a push points
/// at, and suspends again before the notification is handed back. One per extension process: iOS
/// may deliver several pushes to the same process, one after another.
actor NotificationEngine {
    static let shared = NotificationEngine()

    enum Outcome {
        /// Messages that arrived, with their room when it is known. `isNew` is false for unread
        /// messages the app received before it suspended, which its badge count already includes.
        case messages([EngineMessage], room: NotificationRoom?, isNew: Bool = true)
        /// The app received the message before it suspended, and nothing from the last couple of
        /// minutes is still unread.
        case alreadySeen(room: NotificationRoom?)
        /// Nothing could be read (an error, out of time, or the app's engine still running, which
        /// it does while Hivee is half-visible); the room, if the push named one.
        case nothing(room: NotificationRoom?)
    }

    /// How far back an unread message still counts as the one a late push was for.
    private static let recentUnread: TimeInterval = 120
    /// How many older messages a push reads before the one it was for, before leaving it to the app.
    private static let maxRefetches = 5

    private var controller: hivee_chat_ctrl?
    private var storeOpen = false
    /// Set once `/_start` has succeeded; until then every push retries the whole start.
    private var started = false
    private var userID: Int64?
    private let logger = Logger(subsystem: "Hivee", category: "NotificationExtension")

    func receive(nonce: String, message: String, until deadline: Date) async -> Outcome {
        guard await appLetsGo(until: deadline) else {
            // Hidden by the app if it is on screen; kept if it is only half-visible.
            ExtensionTrace.note("app active")
            return .nothing(room: nil)
        }
        guard EngineHandoff.database.tryLock() == .taken else {
            ExtensionTrace.note("database taken")
            return .nothing(room: nil)
        }
        // Registered before closing, so the lock goes only after the store is closed.
        defer { EngineHandoff.database.unlock() }
        // The app may have asked for its engine between the check and the lock.
        guard !EngineHandoff.appWantsEngine else {
            ExtensionTrace.note("app came back")
            return .nothing(room: nil)
        }
        var room: NotificationRoom?
        // Registered first, so a start that fails after opening the store still closes it.
        defer { close() }
        do {
            try open()
            ExtensionTrace.note("engine open")
            try yieldIfAppIsBack()
            let connectionsReply = try send(NotificationWire.connectionsCommand(nonce: nonce, message: message))
            ExtensionTrace.note("conns reply \(connectionsReply.name): \(ExtensionTrace.shape(connectionsReply.payload))")
            let connections = try NotificationWire.connections(connectionsReply)
            let contactID = connections.lazy.compactMap(\.contactID).first
            room = contactID.flatMap(Self.room)
            let expected = connections.filter { $0.expected != nil }
            ExtensionTrace.note("connections: \(connections.count), expected: \(expected.count), contact: \(contactID != nil), room: \(room != nil)")
            var pending = Set(expected.compactMap(\.expected?.messageID))
            var fetchFailed = false
            // The relay hands out the oldest waiting message first. When that isn't the one the push
            // was for, the connection is asked again once it is processed, by the older one's id.
            var askAgainAfter: [String: PushConnection] = [:]
            var refetches = 0
            func fetch(_ requested: [PushConnection]) throws {
                guard let command = NotificationWire.fetchCommand(requested) else { return }
                let started = Date()
                let fetchReply = try send(command)
                ExtensionTrace.note("fetch reply after \(Int(Date().timeIntervalSince(started) * 1000)) ms, \(fetchReply.name): \(ExtensionTrace.shape(fetchReply.payload))")
                for (connection, result) in zip(requested, try NotificationWire.fetched(fetchReply)) {
                    guard let expectedID = connection.expected?.messageID else { continue }
                    switch result {
                    case .message(let id):
                        ExtensionTrace.note("fetched the expected message: \(id == expectedID)")
                        if let id, id != expectedID { askAgainAfter[id] = connection }
                    case .empty:
                        pending.remove(expectedID)
                    case .failed:
                        pending.remove(expectedID)
                        fetchFailed = true
                    }
                }
            }
            try fetch(expected)
            // The message's content arrives as events; the engine marks each message once it is done with it.
            var messages: [EngineMessage] = []
            while !pending.isEmpty, Date() < deadline {
                try yieldIfAppIsBack()
                guard let event = try poll() else { continue }
                ExtensionTrace.note("event \(event.name)")
                if let id = NotificationWire.processed(event) {
                    pending.remove(id)
                    if let connection = askAgainAfter.removeValue(forKey: id),
                       let expectedID = connection.expected?.messageID, pending.contains(expectedID) {
                        if refetches < Self.maxRefetches {
                            refetches += 1
                            try fetch([connection])
                        } else {
                            // Still behind older messages: it stays on the relay for the app.
                            pending.remove(expectedID)
                            fetchFailed = true
                        }
                    }
                }
                if let userID {
                    messages += MessageWire.messages(in: event, userID: userID)
                        .filter { !$0.isOutgoing && (contactID == nil || $0.contactID == contactID) }
                }
            }
            logger.info("Push read: \(messages.count, privacy: .public) messages, \(pending.count, privacy: .public) still expected")
            ExtensionTrace.note("messages: \(messages.count), still expected: \(pending.count)")
            if !messages.isEmpty { return .messages(messages, room: room) }
            // A relay that failed still holds the message, and a push that named no message can't
            // be checked: either way the notification stays as a fallback.
            guard !expected.isEmpty, pending.isEmpty, !fetchFailed, let contactID, Date() < deadline else { return .nothing(room: room) }
            // The relay had nothing: the app took the message before it suspended. Show it if it is
            // still unread and recent; otherwise it was seen.
            let history = try MessageWire.history(send(MessageWire.historyCommand(contactID: contactID, count: 20)))
            let unread = history.filter { !$0.isOutgoing && $0.isUnread && $0.date > Date().addingTimeInterval(-Self.recentUnread) }
            ExtensionTrace.note("already received; recent unread: \(unread.count)")
            return unread.isEmpty ? .alreadySeen(room: room) : .messages(unread, room: room, isNew: false)
        } catch AppIsBack.back {
            // The app has the message now; this notification goes once delivered.
            ExtensionTrace.note("app came back")
            return .alreadySeen(room: room)
        } catch {
            logger.error("Push could not be read: \(error.localizedDescription, privacy: .public)")
            ExtensionTrace.note("failed: \(error.localizedDescription)")
            return .nothing(room: room)
        }
    }

    private enum AppIsBack: Error { case back }

    /// Stops reading once the app wants its engine back, so it never waits long for the database.
    private func yieldIfAppIsBack() throws {
        if EngineHandoff.appWantsEngine { throw AppIsBack.back }
    }

    /// How long a push waits for an app leaving the screen to suspend its engine, which takes it
    /// about a second.
    private static let appWait: TimeInterval = 8

    /// Waits for the app to let go of its engine. An app on screen keeps it, so that returns at
    /// once; one just leaving the screen or finishing a transfer suspends within seconds; one
    /// still holding it after that is half-visible.
    private func appLetsGo(until deadline: Date) async -> Bool {
        let limit = min(deadline, Date().addingTimeInterval(Self.appWait))
        var asked = false
        while EngineHandoff.appWantsEngine {
            if EngineHandoff.appIsOnScreen { return false }
            if !asked {
                // An app only finishing transfers in the background lets go at once.
                EngineHandoff.notifyExtensionWaiting()
                asked = true
            }
            guard Date() < limit else { return false }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return true
    }

    private func open() throws {
        let storage = controller == nil || !started ? try EngineStorage() : nil
        if controller == nil, let storage {
            hivee_haskell_init_extension()
            var path = Array(storage.prefix.path.utf8CString)
            var key = Array(try storage.databaseKey(create: false).utf8CString)
            var confirmation = Array("yesUp".utf8CString)
            let result = chat_migrate_init_key(&path, &key, 1, &confirmation, 0, &controller)
            try EngineWire.validateMigration(consume(result))
            guard controller != nil else { throw EngineFailure.initialization }
            storeOpen = true
        } else if !storeOpen {
            try checkStoreResult(chat_reopen_store(controller))
            storeOpen = true
            if started { _ = try send(NotificationWire.extensionActivateCommand) }
        }
        guard !started, let storage else { return }
        _ = try send(EngineWire.filePathsCommand(files: storage.files.path, temporary: storage.temporary.path, assets: storage.assets.path))
        // Only the app creates a profile.
        guard let profile = try send("/u").activeProfile() else { throw EngineFailure.unavailable }
        userID = profile.userID
        let reply = try send(NotificationWire.extensionStartCommand)
        guard ["chatStarted", "chatRunning"].contains(reply.name) else { throw EngineFailure.unsupportedResponse }
        started = true
    }

    /// Suspends the engine, giving it a second to acknowledge what it received, then closes the store
    /// so the app can open it.
    private func close() {
        guard let controller, storeOpen else { return }
        if started {
            _ = try? send("/_app suspend 1")
            let limit = Date().addingTimeInterval(2)
            while Date() < limit {
                if let event = try? poll(), event.name == "chatSuspended" { break }
            }
        }
        _ = try? checkStoreResult(chat_close_store(controller))
        storeOpen = false
    }

    private func send(_ command: String) throws -> EngineReply {
        guard let controller, storeOpen else { throw EngineFailure.unavailable }
        var text = Array(command.utf8CString)
        return try EngineWire.decode(consume(chat_send_cmd_retry(controller, &text, 0)))
    }

    private func poll() throws -> EngineReply? {
        guard let controller, storeOpen, let pointer = chat_recv_msg_wait(controller, 100_000) else { return nil }
        let data = try consume(pointer)
        guard !data.isEmpty else { return nil }
        return try? EngineWire.decode(data)
    }

    private func consume(_ pointer: UnsafeMutablePointer<CChar>?) throws -> Data {
        guard let pointer else { throw EngineFailure.unsupportedResponse }
        defer { free(pointer) }
        return Data(bytes: pointer, count: strlen(pointer))
    }

    private func checkStoreResult(_ pointer: UnsafeMutablePointer<CChar>?) throws {
        guard try consume(pointer).isEmpty else { throw EngineFailure.storage }
    }

    private static func room(contactID: Int64) -> NotificationRoom? {
        guard let data = try? Data(contentsOf: SharedContainer.savedRooms) else { return nil }
        return NotificationWire.room(contactID: contactID, in: data)
    }
}
