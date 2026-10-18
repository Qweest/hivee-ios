#if os(iOS)
import SwiftUI
import UIKit

struct MessageHistory: View {
    @ObservedObject var conversation: Conversation
    var inFlightMessageID: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var nearBottom = true
    @State private var hasOpenedHistory = false
    @State private var hasLoadedHistory = false
    var loadHistory: () async -> Void = {}
    private let bottomID = "conversation-bottom"

    var body: some View {
        GeometryReader { viewport in
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(conversation.messages.enumerated()), id: \.element.id) { index, message in
                            MessageBubble(message: message, maximumWidth: max(0, viewport.size.width - 24) * 0.78,
                                          isInFlight: message.id == inFlightMessageID)
                                .padding(.top, spacing(before: index))
                                .transition(entrance(for: message))
                        }
                        Color.clear
                            // Include the bottom spacing in the target so its bottom is the content end.
                            .frame(height: 13)
                            .id(bottomID)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .frame(minHeight: viewport.size.height, alignment: .top)
                    .animation(hasOpenedHistory ? (reduceMotion ? .easeOut(duration: 0.12) : MessageSendAnimation.spring) : nil,
                               value: conversation.liveMessageIDs)
                }
                .defaultScrollAnchor(.bottom, for: .sizeChanges)
                .scrollDismissesKeyboard(.interactively)
                .softTopScrollEdge()
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentSize.height - geometry.visibleRect.maxY <= 80
                } action: { _, isNearBottom in
                    nearBottom = isNearBottom
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
                .task {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    scrollToBottom(proxy, animated: false)
                    hasOpenedHistory = true
                    await loadHistory()
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    hasLoadedHistory = true
                }
                .onChange(of: MessageScrollUpdate(messageIDs: conversation.messages.map(\.id),
                                                 lastSentMessageID: conversation.lastSentMessageID)) { previous, update in
                    guard hasOpenedHistory, update.shouldScroll(after: previous, nearBottom: nearBottom) else { return }
                    scrollToBottom(proxy, animated: hasLoadedHistory)
                }
            }
        }
        .accessibilityIdentifier("chat-message-history")
    }

    private func entrance(for message: ChatMessage) -> AnyTransition {
        guard conversation.liveMessageIDs.contains(message.id) else { return .identity }
        if reduceMotion { return .opacity }
        return .asymmetric(
            insertion: .move(edge: .leading)
                .combined(with: .scale(scale: 0.8, anchor: .leading))
                .combined(with: .opacity),
            removal: .identity)
    }

    private func spacing(before index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        return conversation.messages[index - 1].sender == conversation.messages[index].sender ? 4 : 12
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy, animated: Bool) {
        nearBottom = true
        var transaction = Transaction(animation: animated && !reduceMotion ? MessageSendAnimation.spring : nil)
        transaction.disablesAnimations = !animated || reduceMotion
        withTransaction(transaction) {
            proxy.scrollTo(bottomID, anchor: .bottom)
        }
    }
}

private extension View {
    @ViewBuilder
    func softTopScrollEdge() -> some View {
        if #available(iOS 26, *) {
            scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            self
        }
    }
}

#endif
