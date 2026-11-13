#if os(iOS)
import SwiftUI

/// The room's messages, oldest at the top, opening at the newest. A new message comes into view
/// when the list is already near the bottom; the user's own sends always scroll to it, and
/// anyone reading further up stays where they are.
struct MessageList: View {
    let messages: [ChatMessage]
    var retry: (ChatMessage) -> Void = { _ in }
    var delete: (ChatMessage) -> Void = { _ in }
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var isNearBottom = true

    private enum Metrics {
        static let sameSenderSpacing: CGFloat = 4
        static let newSenderSpacing: CGFloat = 12
        static let margin: CGFloat = 12
        /// How close to the bottom still counts as being at the latest messages.
        static let nearBottom: CGFloat = 80
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                    MessageBubble(message: message, retry: { retry(message) }, delete: { delete(message) })
                        .padding(.top, spacing(before: index))
                }
            }
            .padding(Metrics.margin)
        }
        .scrollPosition($position)
        .defaultScrollAnchor(.bottom)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.maxY >= geometry.contentSize.height - Metrics.nearBottom
        } action: { _, near in
            isNearBottom = near
        }
        .onChange(of: messages.last?.id) { _, _ in
            guard let last = messages.last else { return }
            // A message written here and not stored yet is one the user just sent.
            if (last.isOutgoing && last.itemID == nil) || isNearBottom {
                position.scrollTo(edge: .bottom)
            }
        }
    }

    private func spacing(before index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        return messages[index - 1].isOutgoing == messages[index].isOutgoing
            ? Metrics.sameSenderSpacing : Metrics.newSenderSpacing
    }
}

#if DEBUG
private struct MessageListPreview: View {
    let count: Int

    var body: some View {
        let start = Date(timeIntervalSince1970: 1_794_564_000)
        let messages = (0..<count).map { index in
            ChatMessage.stored(itemID: Int64(index), isOutgoing: index % 3 == 0,
                               text: index % 5 == 0 ? "A longer message that wraps onto a second line, number \(index)" : "Message \(index)",
                               date: start.addingTimeInterval(Double(index) * 60), isFailed: index == count - 1 && count > 1)
        }
        MessageList(messages: messages)
            .background(BubbleAppearance.color(index: 2, dark: false).ignoresSafeArea())
    }
}

#Preview("Conversation") { MessageListPreview(count: 40) }
#Preview("Empty") { MessageListPreview(count: 0) }
#Preview("Dark") { MessageListPreview(count: 40).preferredColorScheme(.dark) }
#Preview("Large text") { MessageListPreview(count: 40).environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
