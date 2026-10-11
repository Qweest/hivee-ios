import Foundation

/// Temporary offline dependency, used by this UI-only app and interactive previews.
enum DemoConversationFactory {
    static func make(populated: Bool = true) -> Conversation {
        let conversation = Conversation(messages: populated ? ChatMessage.fixtures : [])
        conversation.sendMessage = { text in ChatMessage(sender: .local, text: text) }
        return conversation
    }
}
