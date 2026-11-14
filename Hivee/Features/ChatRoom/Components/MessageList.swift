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
    /// Set just after the list first appears. Messages already there when the room opens, or
    /// shown when it reopens, never pop in; only ones arriving afterwards do.
    @State private var isShowing = false
    @State private var contentOffsetY: CGFloat = 0
    @State private var isAtEnd = true
    /// How much of the room the keyboard covers now, above the home indicator area.
    @State private var keyboardOverlap: CGFloat = 0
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
                            .popsIn(isShowing && message.arrivedLive)
                            .padding(.top, spacing(before: index))
                    }
                }
                .padding(Metrics.margin)
            }
        }
        .scrollPosition($position)
        // Dragging the messages down pulls the keyboard down with the finger, as in Messages.
        .scrollDismissesKeyboard(.interactively)
        // A short conversation starts at the top, under the header, so a new message appears below
        // the last one and nothing above it moves. The placeholder sits centered. The list always
        // opens at its end.
        .defaultScrollAnchor(messages.isEmpty ? .center : .top, for: .alignment)
        .defaultScrollAnchor(.bottom, for: .initialOffset)
        // At the very end, keep the end in view when the room or the content changes size: the
        // composer growing with a longer message, a reload adding messages, the keyboard opening
        // or closing. Anywhere else this changes nothing. The placeholder stays centered.
        .defaultScrollAnchor(messages.isEmpty ? .center : .bottom, for: .sizeChanges)
        // Messages always bounce, even when they fit, and can be dragged to pull the keyboard down;
        // the invite and the spinner stay still unless they do not fit.
        .scrollBounceBehavior(messages.isEmpty ? .basedOnSize : .always)
        .scrollEdges()
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.visibleRect.maxY >= geometry.contentSize.height - Metrics.nearBottom
        } action: { _, near in
            isNearBottom = near
        }
        // Where the list is: its offset from the top of the content, as `scrollTo(y:)` takes it (the
        // raw offset also counts the space under the header), and whether the bottom of the visible
        // messages reaches the end of the content. The end check holds while the keyboard resizes
        // the room too, since the bottom anchor keeps the end in place through it.
        .onScrollGeometryChange(for: ListPosition.self) { geometry in
            let y = geometry.contentOffset.y + geometry.contentInsets.top
            return ListPosition(y: y, isAtEnd: y + geometry.containerSize.height >= geometry.contentSize.height - 1)
        } action: { _, position in
            contentOffsetY = position.y
            isAtEnd = position.isAtEnd
        }
        // The keyboard moves the conversation with it, wherever it is scrolled to: what sat just
        // above the composer stays just above it, as in Messages. Started from the keyboard's own
        // notification so it moves together with the keyboard, not after the room has resized.
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) {
            followKeyboard(overlap: KeyboardOverlap.height(in: $0))
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            followKeyboard(overlap: 0)
        }
        // Open at the newest message, without animation, whether the messages are there when the
        // room appears or arrive just after. Done on the next layout pass, once the room has its
        // final size; the bottom anchor keeps it there afterwards. Without this, a list that
        // filled after appearing empty, or one created during the zoom, could stop short.
        .onAppear {
            if !messages.isEmpty { settleAtBottom() }
            DispatchQueue.main.async { isShowing = true }
        }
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

    private func followKeyboard(overlap: CGFloat) {
        let delta = overlap - keyboardOverlap
        keyboardOverlap = overlap
        // At the end the bottom anchor already keeps the end in view as the room resizes with the
        // keyboard, both ways; scrolling as well would run a second motion against it.
        guard delta != 0, !messages.isEmpty, !isAtEnd else { return }
        let target = contentOffsetY + delta
        // The room resizes in the same update as this notification, and a scroll started there
        // jumps instead of animating; a turn later it animates.
        DispatchQueue.main.async {
            withAnimation(Metrics.keyboard) { position.scrollTo(y: target) }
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
    /// Content blurs softly under the header and under the composer or footer.
    func scrollEdges() -> some View {
        scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
    }
}

/// A message from the other person popping into view: it grows out of its bottom-leading corner
/// as it slides in from the left, on the shared spring; with Reduce Motion it fades in. Only the
/// drawing moves: the message has its full space from the first frame, so nothing around it
/// shifts.
private struct PopIn: ViewModifier {
    @State private var isShown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ pops: Bool) { _isShown = State(initialValue: !pops) }

    func body(content: Content) -> some View {
        content
            .scaleEffect(isShown || reduceMotion ? 1 : MessageListMetrics.popScale, anchor: .bottomLeading)
            .offset(x: isShown || reduceMotion ? 0 : -MessageListMetrics.popTravel)
            .opacity(isShown ? 1 : 0)
            .onAppear {
                guard !isShown else { return }
                withAnimation(Motion.spring(reduceMotion: reduceMotion)) { isShown = true }
            }
    }
}

private extension View {
    func popsIn(_ pops: Bool) -> some View { modifier(PopIn(pops)) }
}

/// Where the list is scrolled to; see `MessageList`.
private struct ListPosition: Equatable {
    var y: CGFloat
    var isAtEnd: Bool
}

private enum MessageListMetrics {
    /// How small, and how far to the left, a new message from the other person starts.
    static let popScale: CGFloat = 0.6
    static let popTravel: CGFloat = 24
    static let sameSenderSpacing: CGFloat = 4
    static let newSenderSpacing: CGFloat = 12
    static let margin: CGFloat = 12
    /// How close to the bottom still counts as being at the latest messages.
    static let nearBottom: CGFloat = 80
    /// Close to the keyboard's own curve, which SwiftUI cannot use directly.
    static let keyboard = Animation.interpolatingSpring(mass: 3, stiffness: 1000, damping: 500)
}

/// How far the keyboard in a will-show notification reaches into the key window, not counting the
/// bottom safe area it replaces.
private enum KeyboardOverlap {
    static func height(in notification: Notification) -> CGFloat {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
              let window = UIApplication.shared.connectedScenes
                .compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first,
              let screen = window.windowScene?.screen else { return 0 }
        let keyboard = window.convert(frame, from: screen.coordinateSpace)
        return max(0, window.bounds.maxY - window.safeAreaInsets.bottom - keyboard.minY)
    }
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

/// A short conversation that keeps receiving: five messages from the other person arrive one by
/// one, each popping in, the way live messages do.
private struct ReceivingPreview: View {
    @State private var conversation = Conversation(messages: Array(DemoMessages.conversation(count: 4).dropLast()))
    private static let incoming = ["Are you there?", "Just landed 🛬", "The queue at passport control is endless",
                                   "Grabbing a coffee first", "See you in 20!"]

    var body: some View {
        MessageList(messages: conversation.messages, newMessageCount: conversation.newMessageCount) {
            EmptyView()
        }
        .background(BubbleAppearance.color(index: 2, dark: false).ignoresSafeArea())
        .task {
            for (index, text) in Self.incoming.enumerated() {
                try? await Task.sleep(for: .seconds(1.2))
                conversation.apply([.stored(itemID: Int64(100 + index), isOutgoing: false, text: text, date: .now)])
            }
        }
    }
}

#Preview("Receiving") { ReceivingPreview() }
#endif

#endif
