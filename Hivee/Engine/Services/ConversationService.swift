#if os(iOS)
import Combine
import Foundation

/// Each room's messages with its engine contact: loading the latest history when a room opens,
/// following new messages and status changes, and sending, retrying and deleting messages
/// optimistically. Every change shows at once; the engine works in the background.
@MainActor
final class ConversationService: ObservableObject {
    private let runtime: EngineRuntime
    private let rooms: RoomService
    private var subscriptions = Set<AnyCancellable>()
    private var store: ChatRoomStore { rooms.chatRooms }

    /// How many of the latest messages a room shows.
    private static let historyCount = 200

    init(runtime: EngineRuntime, rooms: RoomService) {
        self.runtime = runtime
        self.rooms = rooms
        runtime.events.sink { [weak self] event in self?.receive(event) }.store(in: &subscriptions)
        runtime.$state.sink { [weak self] state in
            // Readiness marks startup or a return to the foreground: catch up on rooms already
            // opened, in case messages arrived while the app was suspended.
            guard let self, case .running = state else { return }
            for id in self.store.conversations.keys { Task { await self.load(id) } }
        }.store(in: &subscriptions)
    }

    func actions(for id: UUID) -> MessageActions {
        MessageActions(load: { [weak self] in await self?.load(id) },
                       send: { [weak self] text in self?.send(text, in: id) },
                       retry: { [weak self] message in self?.retry(message, in: id) },
                       delete: { [weak self] message in self?.delete(message, in: id) })
    }

    // MARK: Loading and following

    func load(_ id: UUID) async {
        guard let contact = rooms.contact(for: id) else { return }
        // An entry from now on lets new messages merge in while the history loads.
        store.updateConversation(id) { _ in }
        guard let reply = try? await runtime.command(MessageWire.historyCommand(contactID: contact.contactID,
                                                                                count: Self.historyCount)),
              let history = try? MessageWire.history(reply) else { return }
        // Failing quietly keeps what the room already shows; the next opening tries again.
        store.updateConversation(id) { $0.load(history.map(Self.chatMessage)) }
    }

    private func receive(_ event: EngineReply) {
        guard MessageWire.messageEvents.contains(event.name), case .running(let profile) = runtime.state else { return }
        let messages = MessageWire.messages(in: event, userID: profile.userID)
        let byRoom = Dictionary(grouping: messages) { message in
            message.contactID.flatMap { rooms.room(forContact: $0, userID: profile.userID) }
        }
        for (id, messages) in byRoom {
            // Rooms not opened yet load everything when they open.
            guard let id, store.hasConversation(id) else { continue }
            store.updateConversation(id) { $0.apply(messages.map(Self.chatMessage)) }
        }
    }

    // MARK: Sending, retrying, deleting

    private func send(_ text: String, in id: UUID) {
        guard let contact = rooms.contact(for: id) else { return }
        let message = ChatMessage.local(text: text)
        store.updateConversation(id) { $0.append(message) }
        Task {
            do {
                let stored = try MessageWire.sent(try await runtime.command(
                    try MessageWire.sendCommand(contactID: contact.contactID, text: text)))
                store.updateConversation(id) { $0.resolve(message.id, with: Self.chatMessage(stored)) }
            } catch {
                store.updateConversation(id) { $0.markFailed(message.id) }
            }
        }
    }

    private func retry(_ message: ChatMessage, in id: UUID) {
        delete(message, in: id)
        send(message.text, in: id)
    }

    /// Optimistic: the message goes at once and comes back if the engine refuses.
    private func delete(_ message: ChatMessage, in id: UUID) {
        var removed: (message: ChatMessage, index: Int)?
        store.updateConversation(id) { removed = $0.remove(message.id) }
        guard let removed, let itemID = removed.message.itemID, let contact = rooms.contact(for: id) else { return }
        Task {
            do {
                try MessageWire.validateDeletion(try await runtime.command(
                    MessageWire.deleteCommand(contactID: contact.contactID, itemIDs: [itemID])))
                store.updateConversation(id) { $0.finishDeleting(itemID) }
            } catch {
                store.updateConversation(id) { $0.restore(removed.message, at: removed.index) }
            }
        }
    }

    private static func chatMessage(_ message: EngineMessage) -> ChatMessage {
        .stored(itemID: message.itemID, isOutgoing: message.isOutgoing, text: message.text,
                date: message.date, isFailed: message.isFailed)
    }
}
#endif
