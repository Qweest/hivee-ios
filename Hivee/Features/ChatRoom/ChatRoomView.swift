#if os(iOS)
import SwiftUI

/// A room opened from Home. There is no messaging yet: the screen shows the room's invite link
/// as a QR code with a share button, over the room background, plus the room menu.
struct ChatRoomView: View {
    let room: Room
    /// Returns the room's invite link, creating it if needed; throws when it cannot be made.
    let loadInvite: () async throws -> URL
    /// Creating the link failed; the screen's owner returns to Home and explains.
    let inviteFailed: () -> Void
    let deleteRoom: () -> Void
    @State private var inviteURL: URL?
    @State private var confirmsDeletion = false

    /// `inviteURL` is the saved link, shown at once; nil shows the spinner until it is created.
    init(room: Room, inviteURL: URL?, loadInvite: @escaping () async throws -> URL,
         inviteFailed: @escaping () -> Void, deleteRoom: @escaping () -> Void) {
        self.room = room
        self.loadInvite = loadInvite
        self.inviteFailed = inviteFailed
        self.deleteRoom = deleteRoom
        _inviteURL = State(initialValue: inviteURL)
    }

    var body: some View {
        ZStack {
            RoomBackground(room: room)
            InvitePanel(url: inviteURL)
        }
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
        .task {
            guard inviteURL == nil else { return }
            do {
                let url = try await loadInvite()
                guard !Task.isCancelled else { return }
                inviteURL = url
            } catch {
                // Leaving the room before the link is ready is not a failure.
                guard !Task.isCancelled else { return }
                inviteFailed()
            }
        }
        .accessibilityIdentifier("chat-room")
    }

    private var optionsSymbol: String {
        if #available(iOS 26, *) { "ellipsis" } else { "ellipsis.circle" }
    }
}

/// A spinner while the link is being created; then the QR card and the share button fade in
/// together as the spinner fades out.
private struct InvitePanel: View {
    let url: URL?

    private enum Metrics {
        static let spacing: CGFloat = 20
        static let fade = Animation.easeInOut(duration: 0.3)
    }

    var body: some View {
        ZStack {
            if let url {
                // Zero blend spacing: the card and the button stay separate glass.
                GlassGroup(spacing: 0) {
                    VStack(spacing: Metrics.spacing) {
                        InviteQRCode(url: url)
                        shareButton(url)
                    }
                }
                .transition(.opacity)
            } else {
                GlassActivityIndicator(label: "Creating invite link")
                    .transition(.opacity)
            }
        }
        .animation(Metrics.fade, value: url)
    }
}

private extension InvitePanel {
    func shareButton(_ url: URL) -> some View {
        ShareLink(item: url) {
            Label("Share invitation", systemImage: "square.and.arrow.up")
        }
        .shareButtonStyle()
        .controlSize(.large)
    }
}

/// Groups related glass into one system container on iOS 26.
private struct GlassGroup<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing, content: content)
        } else {
            content()
        }
    }
}

private extension View {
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

#Preview("Creating link") {
    NavigationStack {
        ChatRoomView(room: previewRoom(), inviteURL: nil,
                     loadInvite: { try await Task.sleep(for: .seconds(3600)); return previewInvite },
                     inviteFailed: {}, deleteRoom: {})
    }
}

#Preview("Link appears") {
    NavigationStack {
        ChatRoomView(room: previewRoom(1), inviteURL: nil,
                     loadInvite: { try await Task.sleep(for: .seconds(1.5)); return previewInvite },
                     inviteFailed: {}, deleteRoom: {})
    }
}

#Preview("Saved link") {
    NavigationStack {
        ChatRoomView(room: previewRoom(), inviteURL: previewInvite,
                     loadInvite: { previewInvite }, inviteFailed: {}, deleteRoom: {})
    }
}

#Preview("Dark") {
    NavigationStack {
        ChatRoomView(room: previewRoom(2), inviteURL: previewInvite,
                     loadInvite: { previewInvite }, inviteFailed: {}, deleteRoom: {})
    }
    .preferredColorScheme(.dark)
}

#Preview("Long name / large text") {
    NavigationStack {
        ChatRoomView(room: previewRoom(name: "Holographic White House"), inviteURL: previewInvite,
                     loadInvite: { previewInvite }, inviteFailed: {}, deleteRoom: {})
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
#endif

#endif
