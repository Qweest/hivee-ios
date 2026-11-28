import Foundation
import OSLog

/// The extension's own engine session. It opens the shared database only while the app's engine is
/// suspended, starts without subscribing to every connection, fetches the one message a push points
/// at, and suspends again before the notification is handed back. One per extension process: iOS
/// may deliver several pushes to the same process, one after another.
actor NotificationEngine {
    static let shared = NotificationEngine()

    enum Outcome {
        /// The app's engine is running and already has the message.
        case appActive
        /// Messages that arrived, with their room when it is known.
        case messages([EngineMessage], room: NotificationRoom?)
        /// The relay had nothing new: the app received the message before it suspended, and
        /// nothing from the last couple of minutes is still unread.
        case alreadySeen(room: NotificationRoom?)
        /// Nothing could be read (an error or out of time); the room, if the push named one.
        case nothing(room: NotificationRoom?)
    }

    /// How far back an unread message still counts as the one a late push was for.
    private static let recentUnread: TimeInterval = 120

    private var controller: hivee_chat_ctrl?
    private var storeOpen = false
    private var userID: Int64?
    private let logger = Logger(subsystem: "Hivee", category: "NotificationExtension")

    func receive(nonce: String, message: String, until deadline: Date) async -> Outcome {
        guard await appIsSuspended(until: deadline) else {
            ExtensionTrace.note("app active")
            return .appActive
        }
        EngineHandoff.setExtensionBusy(true)
        defer { EngineHandoff.setExtensionBusy(false) }
        var room: NotificationRoom?
        do {
            try open()
            ExtensionTrace.note("engine open")
            defer { close() }
            let connectionsReply = try send(NotificationWire.connectionsCommand(nonce: nonce, message: message))
            ExtensionTrace.note("conns reply \(connectionsReply.name): \(ExtensionTrace.shape(connectionsReply.payload))")
            let connections = try NotificationWire.connections(connectionsReply)
            let contactID = connections.lazy.compactMap(\.contactID).first
            room = contactID.flatMap(Self.room)
            ExtensionTrace.note("contact found: \(contactID != nil), rooms file readable: \((try? Data(contentsOf: SharedContainer.rooms.appending(path: "rooms.json"))) != nil)")
            ExtensionTrace.note("connections: \(connections.count), expected: \(connections.filter { $0.expected != nil }.count), room: \(room != nil)")
            let expected = connections.filter { $0.expected != nil }
            var pending = Set(expected.compactMap(\.expected?.messageID))
            if let command = NotificationWire.fetchCommand(expected) {
                let started = Date()
                let fetchReply = try send(command)
                ExtensionTrace.note("fetch reply after \(Int(Date().timeIntervalSince(started) * 1000)) ms, \(fetchReply.name): \(ExtensionTrace.shape(fetchReply.payload))")
                let fetched = try NotificationWire.fetched(fetchReply)
                for (connection, hasMessage) in zip(expected, fetched) where !hasMessage {
                    if let id = connection.expected?.messageID { pending.remove(id) }
                }
            }
            // The message's content arrives as events; the engine marks each message once it is done with it.
            var messages: [EngineMessage] = []
            while !pending.isEmpty, Date() < deadline {
                guard let event = try poll() else { continue }
                ExtensionTrace.note("event \(event.name)")
                if let processed = NotificationWire.processed(event) { pending.remove(processed.messageID) }
                if let userID {
                    messages += MessageWire.messages(in: event, userID: userID)
                        .filter { !$0.isOutgoing && (contactID == nil || $0.contactID == contactID) }
                }
            }
            logger.info("Push read: \(messages.count, privacy: .public) messages, \(pending.count, privacy: .public) still expected")
            ExtensionTrace.note("messages: \(messages.count), still expected: \(pending.count)")
            if !messages.isEmpty { return .messages(messages, room: room) }
            guard pending.isEmpty, let contactID else { return .nothing(room: room) }
            // The relay had nothing: the app took the message before it suspended. Show it if it is
            // still unread and recent; otherwise it was seen.
            let history = try MessageWire.history(send(MessageWire.historyCommand(contactID: contactID, count: 20)))
            let unread = history.filter { !$0.isOutgoing && $0.isUnread && $0.date > Date().addingTimeInterval(-Self.recentUnread) }
            ExtensionTrace.note("already received; recent unread: \(unread.count)")
            return unread.isEmpty ? .alreadySeen(room: room) : .messages(unread, room: room)
        } catch {
            logger.error("Push could not be read: \(error.localizedDescription, privacy: .public)")
            ExtensionTrace.note("failed: \(error.localizedDescription)")
            return .nothing(room: room)
        }
    }

    /// Waits for the app's engine to be suspended. An app just leaving the screen, half-visible in
    /// the app switcher or Control Center, or finishing a transfer, suspends within seconds; one
    /// still active after that is on screen and shows the message itself.
    private func appIsSuspended(until deadline: Date) async -> Bool {
        let limit = min(deadline, Date().addingTimeInterval(8))
        var asked = false
        while true {
            switch EngineHandoff.appState {
            case .suspended, nil: return true
            case .active, .suspending:
                if !asked {
                    // An app only finishing transfers in the background lets go at once.
                    EngineHandoff.notifyExtensionWaiting()
                    asked = true
                }
                guard Date() < limit else { return false }
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
    }

    private func open() throws {
        if controller == nil {
            hivee_haskell_init_extension()
            let storage = try EngineStorage()
            var path = Array(storage.prefix.path.utf8CString)
            var key = Array(try storage.databaseKey(create: false).utf8CString)
            var confirmation = Array("yesUp".utf8CString)
            let result = chat_migrate_init_key(&path, &key, 1, &confirmation, 0, &controller)
            try EngineWire.validateMigration(consume(result))
            guard controller != nil else { throw EngineFailure.initialization }
            storeOpen = true
            _ = try send(EngineWire.filePathsCommand(files: storage.files.path, temporary: storage.temporary.path, assets: storage.assets.path))
            // Only the app creates a profile.
            guard let profile = try send("/u").activeProfile() else { throw EngineFailure.unavailable }
            userID = profile.userID
            let reply = try send(NotificationWire.extensionStartCommand)
            guard ["chatStarted", "chatRunning"].contains(reply.name) else { throw EngineFailure.unsupportedResponse }
        } else if !storeOpen {
            try checkStoreResult(chat_reopen_store(controller))
            storeOpen = true
            _ = try send(NotificationWire.extensionActivateCommand)
        }
    }

    /// Suspends the engine, giving it a second to acknowledge what it received, then closes the store
    /// so the app can open it.
    private func close() {
        guard let controller, storeOpen else { return }
        _ = try? send("/_app suspend 1")
        let limit = Date().addingTimeInterval(2)
        while Date() < limit {
            if let event = try? poll(), event.name == "chatSuspended" { break }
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
        guard let data = try? Data(contentsOf: SharedContainer.rooms.appending(path: "rooms.json")) else { return nil }
        return NotificationWire.room(contactID: contactID, in: data)
    }
}
