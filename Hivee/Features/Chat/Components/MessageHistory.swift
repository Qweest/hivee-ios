#if os(iOS)
import SwiftUI
import UIKit

struct MessageHistory: View {
    @ObservedObject var conversation: Conversation
    var inFlightMessageID: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var nearBottom = true
    @State private var hasLoadedHistory = false
    var loadHistory: () async -> UUID? = { nil }
    var visibleMessages: (Set<UUID>) -> Void = { _ in }
    @State private var firstUnreadID: UUID?
    @State private var visibleTargets = Set<UUID>()
    @State private var hasShownFirstUnread = false
    @State private var scrollPosition = ScrollPosition(edge: .bottom)

    var body: some View {
        GeometryReader { viewport in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(conversation.messages.enumerated()), id: \.element.id) { index, message in
                        VStack(spacing: 0) {
                            if message.id == firstUnreadID {
                                unreadDivider
                            }
                            MessageBubble(message: message, maximumWidth: max(0, viewport.size.width - 24) * 0.78,
                                          isInFlight: message.id == inFlightMessageID)
                                .padding(.top, spacing(before: index))
                        }
                        .transition(entrance(for: message))
                    }
                    Color.clear.frame(height: 13)
                }
                .scrollTargetLayout()
                .padding(.horizontal, 12)
                .padding(.top, 12)
                .frame(minHeight: viewport.size.height, alignment: .top)
                .animation(hasLoadedHistory ? (reduceMotion ? .easeOut(duration: 0.12) : MessageSendAnimation.spring) : nil,
                           value: conversation.liveMessageIDs)
            }
            .scrollPosition($scrollPosition)
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(.bottom, for: .sizeChanges)
            .scrollDismissesKeyboard(.interactively)
            .softTopScrollEdge()
            .onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentSize.height - geometry.visibleRect.maxY <= 80
            } action: { _, isNearBottom in
                nearBottom = isNearBottom
            }
            .onScrollTargetVisibilityChange(idType: UUID.self, threshold: 0.01) { ids in
                visibleTargets = Set(ids)
                if let firstUnreadID, visibleTargets.contains(firstUnreadID) { hasShownFirstUnread = true }
                reportVisibleMessages()
            }
            .contentShape(Rectangle())
            .onTapGesture {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
            }
            .task {
                let unreadID = await loadHistory()
                guard !Task.isCancelled else { return }
                firstUnreadID = unreadID
                await Task.yield()
                guard !Task.isCancelled else { return }
                if let firstUnreadID {
                    nearBottom = false
                    var transaction = Transaction(animation: nil)
                    transaction.disablesAnimations = true
                    withTransaction(transaction) {
                        // Leave a little preceding context above the divider.
                        scrollPosition.scrollTo(id: firstUnreadID, anchor: UnitPoint(x: 0.5, y: 0.1))
                    }
                } else {
                    scrollToBottom(animated: false)
                }
                await Task.yield()
                guard !Task.isCancelled else { return }
                hasLoadedHistory = true
                reportVisibleMessages()
            }
            .onDisappear { visibleMessages([]) }
            .onChange(of: MessageScrollUpdate(messageIDs: conversation.messages.map(\.id),
                                             lastSentMessageID: conversation.lastSentMessageID)) { previous, update in
                guard hasLoadedHistory, update.shouldScroll(after: previous, nearBottom: nearBottom) else { return }
                scrollToBottom(animated: true)
            }
        }
        .accessibilityIdentifier("chat-message-history")
    }

    private func reportVisibleMessages() {
        // Ignore the transient bottom viewport before the opening jump reaches New.
        guard hasLoadedHistory, firstUnreadID == nil || hasShownFirstUnread else { return }
        visibleMessages(visibleTargets)
    }

    private var unreadDivider: some View {
        HStack(spacing: 10) {
            Color.secondary.opacity(0.3).frame(height: 1).accessibilityHidden(true)
            Text("New")
                .font(.caption.weight(.medium))
                .fixedSize(horizontal: false, vertical: true)
            Color.secondary.opacity(0.3).frame(height: 1).accessibilityHidden(true)
        }
        .foregroundStyle(.secondary)
        .padding(.vertical, 12)
        .accessibilityAddTraits(.isHeader)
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

    private func scrollToBottom(animated: Bool) {
        nearBottom = true
        var transaction = Transaction(animation: animated && !reduceMotion ? MessageSendAnimation.spring : nil)
        transaction.disablesAnimations = !animated || reduceMotion
        withTransaction(transaction) {
            scrollPosition.scrollTo(edge: .bottom)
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
