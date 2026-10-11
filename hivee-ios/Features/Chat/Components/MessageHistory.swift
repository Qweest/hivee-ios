#if os(iOS)
import SwiftUI

struct MessageHistory: View {
    @ObservedObject var conversation: Conversation
    var inFlightMessageID: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var nearBottom = true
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
                                .transition(reduceMotion ? .opacity : .identity)
                        }
                        Color.clear
                            // Include the bottom spacing in the target so its bottom is the content end.
                            .frame(height: 13)
                            .id(bottomID)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .frame(minHeight: viewport.size.height, alignment: .top)
                    .animation(reduceMotion ? .easeOut(duration: 0.12) : MessageSendAnimation.spring,
                               value: conversation.messages.count)
                    .background {
                        GeometryReader { content in
                            Color.clear.preference(key: HistoryBottomPreference.self,
                                                   value: content.frame(in: .named("message-history")).maxY)
                        }
                    }
                }
                .coordinateSpace(name: "message-history")
                .scrollDismissesKeyboard(.interactively)
                .softTopScrollEdge()
                .onPreferenceChange(HistoryBottomPreference.self) { bottom in
                    nearBottom = bottom <= viewport.size.height + 80
                }
                .task {
                    await Task.yield()
                    proxy.scrollTo(bottomID, anchor: .bottom)
                }
                .onChange(of: conversation.lastSentMessageID) { _ in
                    scrollToBottom(proxy)
                }
                .onChange(of: conversation.messages.last?.id) { _ in
                    if nearBottom, conversation.messages.last?.sender == .partner { scrollToBottom(proxy) }
                }
                .onChange(of: viewport.size.height) { _ in
                    // Follow keyboard/composer resizing only when already reading the latest messages.
                    if nearBottom { scrollToBottom(proxy) }
                }
            }
        }
        .accessibilityIdentifier("chat-message-history")
    }

    private func spacing(before index: Int) -> CGFloat {
        guard index > 0 else { return 0 }
        return conversation.messages[index - 1].sender == conversation.messages[index].sender ? 4 : 12
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : MessageSendAnimation.spring) {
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

private struct HistoryBottomPreference: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

#endif
