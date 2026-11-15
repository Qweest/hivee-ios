#if os(iOS)
import SwiftUI

/// A room opened from Home: its invite as a QR code with a share button, a spinner while the
/// invite is created or someone is connecting, and once connected its messages with the
/// composer, or with the empty-room footer once the other person has deleted the room. The room
/// menu deletes the room.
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Once connected: the messages, with the composer or footer pinned to the keyboard.
            if isConnected {
                MessageCollection(messages: messages, newMessageCount: newMessageCount, unreadCount: unreadCount,
                                  hasLeft: state == .left,
                                  retry: actions.retry, delete: actions.delete, seen: actions.seen,
                                  launch: sendLaunch,
                                  bar: barContent.animation(Motion.spring(reduceMotion: reduceMotion), value: bottomBar))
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
        // The other person deleted the room: the keyboard closes before the composer gives way to
        // the footer, rather than vanishing with the field.
        .onChange(of: state) { _, state in
            if state == .left { isComposerFocused = false }
        }
        .accessibilityIdentifier("chat-room")
    }

    @ViewBuilder
    private var barContent: some View {
        switch bottomBar {
        case .composer:
            MessageComposer(send: send, fieldChanged: { composerField = $0 }, isFocused: $isComposerFocused)
                .padding(.horizontal, 12)
                .padding(.top, 16)
                .padding(.bottom, 8)
                .slidesUpOnAppear()
                .transition(barRemoval)
        case .emptyRoomFooter:
            EmptyRoomFooter { confirmsDeletion = true }
                .padding(.horizontal, 12)
                .padding(.top, 16)
                .padding(.bottom, 8)
                .slidesUpOnAppear()
                .transition(barRemoval)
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

    private enum BottomBar { case none, composer, emptyRoomFooter }

    private var bottomBar: BottomBar {
        switch state {
        case .ready: return .composer
        case .left: return .emptyRoomFooter
        case .creatingInvite, .invite, .connecting: return .none
        }
    }

    /// Leaving slides down out of view; arriving is handled by `slidesUpOnAppear`, which also
    /// covers a room that opens already connected.
    private var barRemoval: AnyTransition {
        .asymmetric(insertion: .identity,
                    removal: reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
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

/// Slides the bar up into place from below and fades it in when it appears. Only the drawing
/// moves: the bar takes its space from the first frame, so the content above it does not shift.
private struct SlideUpOnAppear: ViewModifier {
    @State private var isShown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shown = isShown, reduceMotion = reduceMotion
        content
            .visualEffect { effect, proxy in
                effect.offset(y: shown || reduceMotion ? 0 : proxy.size.height)
            }
            .opacity(isShown ? 1 : 0)
            .onAppear {
                withAnimation(Motion.spring(reduceMotion: reduceMotion)) { isShown = true }
            }
    }
}

private extension View {
    func slidesUpOnAppear() -> some View { modifier(SlideUpOnAppear()) }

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
