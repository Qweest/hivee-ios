import Combine
import Foundation

/// Conversation state with an injected sender. Demo behavior lives outside this model.
final class Conversation: ObservableObject {
    @Published private(set) var messages: [ChatMessage]
    // Only the latest live insertion batch; history merges never add IDs here.
    private(set) var liveMessageIDs: Set<UUID> = []
    let composer = MessageDraft()
    @Published private(set) var lastSentMessageID: UUID?
    @Published private(set) var isSending = false
    @Published var sendError: String?
    var sendMessage: ((String) async throws -> ChatMessage)?

    init(messages: [ChatMessage] = []) {
        self.messages = messages
    }

    var draft: String {
        get { composer.text }
        set { composer.text = newValue }
    }

    @MainActor
    func send() async -> ChatMessage? {
        guard !isSending, let sendMessage else { return nil }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        sendError = nil
        isSending = true
        defer { isSending = false }
        do {
            let message = try await sendMessage(text)
            receive(message)
            if draft.trimmingCharacters(in: .whitespacesAndNewlines) == text { draft = "" }
            lastSentMessageID = message.id
            return message
        } catch {
            sendError = error.localizedDescription
            return nil
        }
    }

    func receive(_ message: ChatMessage) {
        receive([message])
    }

    func receive(_ batch: [ChatMessage]) {
        guard !batch.isEmpty else { return }
        var merged = Dictionary(messages.map { ($0.id, $0) }, uniquingKeysWith: { _, newest in newest })
        var inserted = Set<UUID>()
        for message in batch {
            if merged[message.id] == nil { inserted.insert(message.id) }
            merged[message.id] = message
        }
        let ordered = merged.values.sorted(by: Self.ordered)
        guard ordered != messages else { return }
        if !inserted.isEmpty { liveMessageIDs = inserted }
        messages = ordered
    }

    func load(_ history: [ChatMessage]) {
        // Events can arrive while history loads; merge rather than losing those messages.
        let merged = Dictionary((history + messages).map { ($0.id, $0) }, uniquingKeysWith: { _, newest in newest })
        messages = merged.values.sorted(by: Self.ordered)
    }
    nonisolated private static func ordered(_ a: ChatMessage, _ b: ChatMessage) -> Bool {
        if a.timestamp != b.timestamp { return a.timestamp < b.timestamp }
        return (a.engineItemID ?? 0) < (b.engineItemID ?? 0)
    }
}

/// Keystrokes invalidate the composer, not the conversation history or room background.
final class MessageDraft: ObservableObject {
    @Published var text = ""

    var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
