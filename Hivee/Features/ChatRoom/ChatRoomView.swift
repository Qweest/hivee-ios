#if os(iOS)
import SwiftUI

/// A room opened from Home. There is no messaging yet: the screen shows the room's invite as a
/// QR code with a share button, a spinner while the invite is created or someone is connecting,
/// and the composer once the room is ready, or the empty-room footer once the other person has
/// deleted it. The room menu deletes the room.
struct ChatRoomView: View {
    let room: Room
    let state: RoomConnectionState
    /// Creates the room's invite link if it has none; failures are handled by the screen's owner.
    let prepareInvite: () async -> Void
    let deleteRoom: () -> Void
    @State private var confirmsDeletion = false
    /// Set just after the screen appears, so the composer or footer slides in even when the
    /// room opens already in that state.
    @State private var hasAppeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            RoomBackground(room: room)
            ConnectionPanel(state: state)
        }
        .bottomBar {
            // The composer and the footer share the bar: each slides up from the bottom edge,
            // and switching slides one out while the other slides in.
            switch bottomBar {
            case .composer:
                MessageComposer()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .transition(barTransition)
            case .emptyRoomFooter:
                EmptyRoomFooter { confirmsDeletion = true }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .transition(barTransition)
            case .none:
                EmptyView()
            }
        }
        .animation(Motion.spring(reduceMotion: reduceMotion), value: bottomBar)
        .onAppear { hasAppeared = true }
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
        .accessibilityIdentifier("chat-room")
    }

    private enum BottomBar { case none, composer, emptyRoomFooter }

    private var bottomBar: BottomBar {
        guard hasAppeared else { return .none }
        switch state {
        case .ready: return .composer
        case .left: return .emptyRoomFooter
        case .creatingInvite, .invite, .connecting: return .none
        }
    }

    private var barTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    private var optionsSymbol: String {
        if #available(iOS 26, *) { "ellipsis" } else { "ellipsis.circle" }
    }
}

/// A spinner while the invite is created or someone is connecting; the QR card and share button
/// while the invite waits; nothing once the room is ready or the other person has left. Each change is a cross-fade on the
/// shared no-bounce spring.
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
            case .invite(let url):
                // Zero blend spacing: the card and the button stay separate glass.
                GlassGroup(spacing: 0) {
                    VStack(spacing: Metrics.spacing) {
                        InviteQRCode(url: url)
                        shareButton(url)
                    }
                }
                .transition(.opacity)
            case .connecting:
                GlassActivityIndicator(label: "Connecting")
                    .transition(.opacity)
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

private extension View {
    /// A bar pinned to the bottom edge that insets the content above it: with the system's scroll
    /// edge effect on iOS 26, a plain inset on older versions.
    @ViewBuilder
    func bottomBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        if #available(iOS 26, *) {
            safeAreaBar(edge: .bottom, content: bar)
        } else {
            safeAreaInset(edge: .bottom, content: bar)
        }
    }

    @ViewBuilder
    func shareButtonStyle() -> some View {
        // Prominent styles fill with the app's accent color and draw a white label.
        if #available(iOS 26, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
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

    @ViewBuilder
    private var surface: some View {
        if #available(iOS 26, *) {
            title.glassEffect(.regular, in: .capsule)
        } else {
            title.background(.regularMaterial, in: Capsule())
        }
    }
}

#if DEBUG
private let previewInvite = InviteLink.shareURL(for: "https://smp.example/i#preview-short-link")

private func previewRoom(_ index: Int = 0, name: String? = nil) -> Room {
    let fixture = Room.fixtures(count: index + 1)[index]
    return Room(id: fixture.id, createdAt: fixture.createdAt, name: name ?? fixture.name,
                emoji: fixture.emoji, paletteIndex: fixture.paletteIndex)
}

private func previewRoomScreen(_ state: RoomConnectionState, room: Room = previewRoom()) -> some View {
    NavigationStack {
        ChatRoomView(room: room, state: state, prepareInvite: {}, deleteRoom: {})
    }
}

/// Walks through the creator's states: creating the link, the link, someone joining, ready,
/// and the other person deleting the room.
private struct ConnectionStatesPreview: View {
    @State private var state = RoomConnectionState.creatingInvite

    var body: some View {
        previewRoomScreen(state, room: previewRoom(1))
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
#Preview("Ready") { previewRoomScreen(.ready) }
#Preview("Other person left") { previewRoomScreen(.left) }
#Preview("Other person left, dark") { previewRoomScreen(.left, room: previewRoom(2)).preferredColorScheme(.dark) }
#Preview("All states, cycling") { ConnectionStatesPreview() }
#Preview("Dark") { previewRoomScreen(.invite(previewInvite), room: previewRoom(2)).preferredColorScheme(.dark) }
#Preview("Long name / large text") {
    previewRoomScreen(.invite(previewInvite), room: previewRoom(name: "Holographic White House"))
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif

#endif
