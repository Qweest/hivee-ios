#if os(iOS)
import SwiftUI

struct AppRootView: View {
    @ObservedObject var rooms: RoomService
    let conversations: ConversationService
    @State private var showsPreviewCatalog = false

    var body: some View {
        RoomNavigation(rooms: rooms.rooms, chatRooms: rooms.chatRooms, addRoom: rooms.addRoom,
                       prepareInvite: rooms.prepareInvite(for:), deleteRoom: rooms.deleteRoom,
                       messageActions: conversations.actions(for:), updateRoom: rooms.updateRoom,
                       openInvite: rooms.openInviteLink,
                       isHomeRevealed: rooms.hasStarted, openPreviewCatalog: previewCatalogButton)
            // The cover blocks touches; this also keeps VoiceOver, Voice Control and the keyboard
            // from reaching Home beneath it.
            .accessibilityHidden(!rooms.hasStarted)
            .disabled(!rooms.hasStarted)
            .overlay {
                if !rooms.hasStarted { StartupCoverView() }
            }
            .onOpenURL(perform: rooms.openInviteLink)
#if DEBUG
            .fullScreenCover(isPresented: $showsPreviewCatalog) {
                PreviewCatalog(close: { showsPreviewCatalog = false })
            }
#endif
    }

    /// Debug builds get a button on Home for the preview catalog, so its screens and galleries can
    /// be tried on a device or simulator without Xcode's canvas. Release builds don't have it.
    private var previewCatalogButton: (() -> Void)? {
#if DEBUG
        { showsPreviewCatalog = true }
#else
        nil
#endif
    }
}
#endif
