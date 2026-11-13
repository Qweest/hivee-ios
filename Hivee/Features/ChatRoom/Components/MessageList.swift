#if os(iOS)
import SwiftUI

/// The room's one scroll view: its messages, oldest at the top, opening at the newest. Without
/// messages it shows the given placeholder instead (the invite or a spinner), centered in the
/// visible area and scrolling only when it does not fit. A new message scrolls smoothly into view
/// when the list is already near the bottom; the user's own sends always scroll to it, and
/// anyone reading further up stays where they are.
struct MessageList<Placeholder: View>: View {
    let messages: [ChatMessage]
    /// Goes up only for messages sent here or arriving live, not for history loads.
    var newMessageCount = 0
    var retry: (ChatMessage) -> Void = { _ in }
    var delete: (ChatMessage) -> Void = { _ in }
    @ViewBuilder var placeholder: Placeholder
    @State private var position = ScrollPosition(edge: .bottom)
    @State private var isNearBottom = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias Metrics = MessageListMetrics

    var body: some View {
        ScrollView {
            if messages.isEmpty {
                // One fixed layer the size of the visible room: what the placeholder shows is
                // centered in it and cannot change its size, so a cross-fade never shifts
                // anything. Content taller than the room (landscape, large text) grows the layer
                // and scrolls.
                ZStack {
                    Color.clear.containerRelativeFrame([.horizontal, .vertical])
                    placeholder
                }
            } else {
                // A plain stack, not a lazy one: a lazy stack estimates the heights of rows it
                // has not measured, so a history arriving all at once was pinned to a wrong
                // bottom and opened with extra space under the last message. Every row is
                // measured here, which is cheap at the 200-message history limit.
                VStack(spacing: 0) {
                    ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                        MessageBubble(message: message, retry: { retry(message) }, delete: { delete(message) })
                            .padding(.top, spacing(before: index))
                    }
                }
                .padding(Metrics.margin)
            }
        }
        .scrollPosition($position)
        // Dragging the messages down pulls the keyboard down with the finger, as in Messages.
        .scrollDismissesKeyboard(.interactively)
        // Content that fits sits centered when it is the placeholder and at the bottom when it is
        // a short conversation; the list always opens at its end.
        .defaultScrollAnchor(messages.isEmpty ? .center : .bottom, for: .alignment)
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        // Messages load after the room opens, and a long lazy list refines its height as rows are
        // measured: keep the end in place through both, so the room opens at the newest message.
        // Only messages are pinned to the bottom; the placeholder stays centered.
        .defaultScrollAnchor(messages.isEmpty ? .center : .bottom, for: .sizeChanges)
        // Content that fits, such as the invite or a short conversation, stays still.
        .scrollBounceBehavior(.basedOnSize)
        .softEdges()
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.maxY >= geometry.contentSize.height - Metrics.nearBottom
        } action: { _, near in
            isNearBottom = near
        }
        // Open at the newest message, without animation, whether the messages are there when the
        // room appears or arrive just after. Done on the next layout pass, once the room has its
        // final size; the bottom anchor keeps it there afterwards. Without this, a list that
        // filled after appearing empty, or one created during the zoom, could stop short.
        .onAppear { if !messages.isEmpty { settleAtBottom() } }
        .onChange(of: messages.isEmpty) { _, isEmpty in if !isEmpty { settleAtBottom() } }
        .onChange(of: newMessageCount) { _, _ in
            // History loads never get here: the bottom anchor shows their end at once, without a
            // scroll animation, both on the first fill and on a reload that adds messages.
            guard let last = messages.last else { return }
            // A message written here and not stored yet is one the user just sent.
            if (last.isOutgoing && last.itemID == nil) || isNearBottom {
                withAnimation(Motion.gentle(reduceMotion: reduceMotion)) {
                    position.scrollTo(edge: .bottom)
                }
            }
        }
    }

    private func settleAtBottom() {
        DispatchQueue.main.async {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { position.scrollTo(edge: .bottom) }
        }
    }

    private func spacing(before index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        return messages[index - 1].isOutgoing == messages[index].isOutgoing
            ? Metrics.sameSenderSpacing : Metrics.newSenderSpacing
    }
}

private extension View {
    /// Content blurs softly under the header and under the composer or footer on iOS 26.
    @ViewBuilder
    func softEdges() -> some View {
        if #available(iOS 26, *) {
            scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
        } else {
            self
        }
    }
}

private enum MessageListMetrics {
    static let sameSenderSpacing: CGFloat = 4
    static let newSenderSpacing: CGFloat = 12
    static let margin: CGFloat = 12
    /// How close to the bottom still counts as being at the latest messages.
    static let nearBottom: CGFloat = 80
}

#if DEBUG
private struct MessageListPreview: View {
    let count: Int

    var body: some View {
        // Without messages the placeholder shows centered, as the room's spinner does.
        MessageList(messages: DemoMessages.conversation(count: count)) {
            GlassActivityIndicator(label: "Loading")
        }
            .background(BubbleAppearance.color(index: 2, dark: false).ignoresSafeArea())
    }
}

#Preview("Conversation") { MessageListPreview(count: 40) }
#Preview("Empty, with placeholder") { MessageListPreview(count: 0) }
#Preview("Dark") { MessageListPreview(count: 40).preferredColorScheme(.dark) }
#Preview("Large text") { MessageListPreview(count: 40).environment(\.dynamicTypeSize, .accessibility3) }
#endif

#endif
