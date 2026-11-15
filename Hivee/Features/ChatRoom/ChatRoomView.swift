#if os(iOS)
import SwiftUI

/// A room opened from Home: its invite as a QR code with a share button, a spinner while the
/// invite is created or someone is connecting, and once connected its messages with the
/// composer. Once the other person has deleted the room, the composer goes and the conversation
/// ends with "Left the room". The room menu deletes the room.
struct ChatRoomView: View {
    let room: Room
    let state: RoomConnectionState
    var messages: [ChatMessage] = []
    var newMessageCount = 0
    /// Messages from the other person that were unread when the room opened; they pop in as they
    /// are first seen.
    var unreadCount = 0
    var actions = MessageActions()
    /// Creates the room's invite link if it has none; failures are handled by the screen's owner.
    let prepareInvite: () async -> Void
    let deleteRoom: () -> Void
    @State private var confirmsDeletion = false
    @State private var isComposerFocused = false
    @State private var composerField: ComposerField?
    @State private var sendLaunch: SendLaunch?
    /// What the bar last held, so it keeps showing it while it animates away.
    @State private var lastBar = BottomBar.none
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Once connected: the messages, with the composer pinned to the keyboard.
            if isConnected {
                MessageCollection(messages: messages, newMessageCount: newMessageCount, unreadCount: unreadCount,
                                  hasLeft: state == .left,
                                  retry: actions.retry, delete: actions.delete, seen: actions.seen,
                                  launch: sendLaunch,
                                  bar: BottomBarSlot(isShown: bottomBar != .none) { bar })
                    .ignoresSafeArea()
            }
            // The invite or spinner while connecting, centered, and scrolling only when it does
            // not fit (landscape, large text). It stays in place once connected so it can fade
            // out, but no longer takes touches.
            ScrollView {
                ZStack {
                    Color.clear.containerRelativeFrame([.horizontal, .vertical])
                    ConnectionPanel(state: state)
                }
            }
            .defaultScrollAnchor(.center, for: .alignment)
            .scrollBounceBehavior(.basedOnSize)
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            .allowsHitTesting(!isConnected)
        }
        .background { RoomBackground(room: room) }
        .animation(Motion.spring(reduceMotion: reduceMotion), value: bottomBar)
        .navigationTitle(room.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                RoomTitlePill(name: room.name)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Delete Room", systemImage: "trash", role: .destructive) {
                        confirmsDeletion = true
                    }
                } label: {
                    Label("Room Options", systemImage: optionsSymbol)
                }
                .accessibilityIdentifier("chat-room-options")
            }
        }
        .alert("Delete “\(room.name)”?", isPresented: $confirmsDeletion) {
            Button("Delete", role: .destructive, action: deleteRoom)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This room will be removed from this device.")
        }
        .task(id: state == .creatingInvite) {
            if state == .creatingInvite { await prepareInvite() }
        }
        .task(id: isConnected) {
            if isConnected { await actions.load() }
        }
        // The other person deleted the room: the keyboard closes as the composer leaves, rather
        // than vanishing with the field.
        .onChange(of: bottomBar, initial: true) { _, bar in if bar != .none { lastBar = bar } }
        .onChange(of: state) { _, state in
            if state == .left { isComposerFocused = false }
        }
        .accessibilityIdentifier("chat-room")
    }

    /// The bottom bar, pinned above the keyboard: it enters and leaves as a whole, whatever it
    /// holds, so anything added to it later moves the same way.
    @ViewBuilder
    private var bar: some View {
        barContent
            .padding(.horizontal, 12)
            .padding(.top, 16)
            .padding(.bottom, 8)
    }

    @ViewBuilder
    private var barContent: some View {
        switch bottomBar == .none ? lastBar : bottomBar {
        case .composer:
            MessageComposer(send: send, fieldChanged: { composerField = $0 }, isFocused: $isComposerFocused)
        case .none:
            EmptyView()
        }
    }

    /// Sends, and has the new bubble start from the field, unless Reduce Motion is on. The bubble
    /// takes the field's frame when it first appears; shortly after, the room lets go of it.
    private func send(_ text: String) {
        if !reduceMotion, let composerField, !composerField.frame.isEmpty {
            sendLaunch = SendLaunch(text: text, field: composerField)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { sendLaunch = nil }
        }
        actions.send(text)
    }

    /// Connected now, or connected until the other person left: the room has messages.
    private var isConnected: Bool { state == .ready || state == .left }

    private enum BottomBar { case none, composer }

    private var bottomBar: BottomBar {
        switch state {
        case .ready: return .composer
        case .left, .creatingInvite, .invite, .connecting: return .none
        }
    }


    private var optionsSymbol: String { "ellipsis" }
}

/// A spinner while the invite is created or someone is connecting; the QR card and share button
/// while the invite waits; nothing once the room is ready or the other person has left. Each change
/// is a cross-fade on the shared no-bounce spring. Each is centered on its own in the same place,
/// the spinner underneath the card, so neither pushes the other while they cross-fade.
private struct ConnectionPanel: View {
    let state: RoomConnectionState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Metrics {
        static let spacing: CGFloat = 20
    }

    var body: some View {
        ZStack {
            switch state {
            case .creatingInvite:
                GlassActivityIndicator(label: "Creating invite link")
                    .transition(.opacity)
                    .zIndex(0)
            case .invite(let url):
                // Zero blend spacing: the card and the button stay separate glass.
                GlassGroup(spacing: 0) {
                    VStack(spacing: Metrics.spacing) {
                        InviteQRCode(url: url)
                        shareButton(url)
                    }
                }
                .transition(.opacity)
                .zIndex(1)
            case .connecting:
                GlassActivityIndicator(label: "Connecting")
                    .transition(.opacity)
                    .zIndex(0)
            case .ready, .left:
                EmptyView()
            }
        }
        .animation(Motion.gentle(reduceMotion: reduceMotion), value: state)
    }
}

private extension ConnectionPanel {
    func shareButton(_ url: URL) -> some View {
        ShareLink(item: url) {
            Label("Share invitation", systemImage: "square.and.arrow.up")
        }
        .shareButtonStyle()
        .controlSize(.large)
    }
}

/// The bar away below the screen: one bar-height down and at 40% of its size, shrunk toward its
/// bottom center. Only the drawing moves, so the content above does not shift.
private struct BarAway: ViewModifier {
    let isAway: Bool

    func body(content: Content) -> some View {
        content.visualEffect { [isAway] effect, proxy in
            effect
                .offset(y: isAway ? proxy.size.height : 0)
                .scaleEffect(isAway ? BarAway.scale : 1, anchor: .bottom)
        }
    }

    nonisolated static let scale: CGFloat = 0.4
}

/// Holds the bottom bar and shows or hides it as a whole. Arriving is handled by `BarEntrance`,
/// which also covers a room that opens already connected. Leaving is the entrance in reverse,
/// played before the bar is removed (a removal transition did not play in the bar's own hosting
/// view, pinned to the keyboard, and the bar vanished at once).
private struct BottomBarSlot<Content: View>: View {
    let isShown: Bool
    @ViewBuilder let content: Content
    /// Whether the bar is in the view at all; it stays while it animates away.
    @State private var isPresent: Bool?
    @State private var isLeaving = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if isPresent ?? isShown {
                content
                    .modifier(BarEntrance())
                    .modifier(BarAway(isAway: isLeaving && !reduceMotion))
                    .opacity(isLeaving && reduceMotion ? 0 : 1)
                    .allowsHitTesting(!isLeaving)
                    // Gives up its space as soon as it starts leaving, so the conversation settles
                    // into it while the bar animates away; it keeps drawing from the bottom edge.
                    .frame(height: isLeaving ? 0 : nil, alignment: .bottom)
            }
        }
        .onAppear { isPresent = isShown }
        .onChange(of: isShown) { _, isShown in
            if isShown {
                isLeaving = false
                isPresent = true
            } else {
                withAnimation(Motion.spring(reduceMotion: reduceMotion)) {
                    isLeaving = true
                } completion: {
                    guard !self.isShown else { return }
                    isPresent = false
                    isLeaving = false
                }
            }
        }
    }
}

/// Brings the bar up from away when it appears: sliding up and growing from 40% on the shared
/// spring. It takes its space from the first frame. With Reduce Motion it fades in instead.
private struct BarEntrance: ViewModifier {
    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(BarAway(isAway: !isShown && !reduceMotion))
            .opacity(reduceMotion && !isShown ? 0 : 1)
            .onAppear {
                withAnimation(Motion.spring(reduceMotion: reduceMotion)) { isShown = true }
            }
    }
}

private extension View {

    func shareButtonStyle() -> some View {
        // Prominent styles fill with the app's accent color and draw a white label.
        buttonStyle(.glassProminent)
    }
}

/// The room name centered in the navigation bar on a glass capsule.
private struct RoomTitlePill: View {
    let name: String

    var body: some View {
        surface
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityAddTraits(.isHeader)
    }

    private var title: some View {
        Text(name)
            .font(.headline)
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
    }

    private var surface: some View {
        title.glassEffect(.regular, in: .capsule)
    }
}

#if DEBUG
private let previewInvite = InviteLink.shareURL(for: "https://smp.example/i#preview-short-link")

private func previewRoom(_ index: Int = 0, name: String? = nil) -> Room {
    let fixture = Room.fixtures(count: index + 1)[index]
    return Room(id: fixture.id, createdAt: fixture.createdAt, name: name ?? fixture.name,
                emoji: fixture.emoji, paletteIndex: fixture.paletteIndex)
}

private let previewMessages = DemoMessages.conversation()

private func previewRoomScreen(_ state: RoomConnectionState, room: Room = previewRoom(),
                               messages: [ChatMessage] = []) -> some View {
    NavigationStack {
        ChatRoomView(room: room, state: state, messages: messages, prepareInvite: {}, deleteRoom: {})
    }
}

/// Walks through the creator's states: creating the link, the link, someone joining, ready
/// with a conversation, and the other person deleting the room.
private struct ConnectionStatesPreview: View {
    @State private var state = RoomConnectionState.creatingInvite

    var body: some View {
        previewRoomScreen(state, room: previewRoom(1), messages: previewMessages)
            .task {
                let steps: [RoomConnectionState] = [.invite(previewInvite), .connecting, .ready, .left, .creatingInvite]
                while !Task.isCancelled {
                    for step in steps {
                        try? await Task.sleep(for: .seconds(2))
                        state = step
                    }
                }
            }
    }
}

#Preview("Creating link") { previewRoomScreen(.creatingInvite) }
#Preview("Invite") { previewRoomScreen(.invite(previewInvite)) }
#Preview("Connecting") { previewRoomScreen(.connecting) }
#Preview("Ready, empty") { previewRoomScreen(.ready) }
#Preview("Conversation") { previewRoomScreen(.ready, messages: previewMessages) }
#Preview("Long conversation") { previewRoomScreen(.ready, messages: DemoMessages.conversation(count: 150)) }
#Preview("Conversation, dark / large text") {
    previewRoomScreen(.ready, room: previewRoom(2), messages: previewMessages)
        .preferredColorScheme(.dark)
        .environment(\.dynamicTypeSize, .accessibility3)
}
#Preview("Other person left") { previewRoomScreen(.left, messages: previewMessages) }
#Preview("Other person left, dark") { previewRoomScreen(.left, room: previewRoom(2)).preferredColorScheme(.dark) }
#Preview("All states, cycling") { ConnectionStatesPreview() }
#Preview("Dark") { previewRoomScreen(.invite(previewInvite), room: previewRoom(2)).preferredColorScheme(.dark) }
#Preview("Long name / large text") {
    previewRoomScreen(.invite(previewInvite), room: previewRoom(name: "Holographic White House"))
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif

#endif
