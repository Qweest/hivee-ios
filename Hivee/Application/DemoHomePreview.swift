#if os(iOS) && DEBUG
import SwiftUI

/// Session-only rooms for previews, with the real Home and room navigation. No engine or
/// persistence: invite links are made up after a short delay (or fail when asked to), and a
/// made-up partner joins a few seconds after a link appears.
struct DemoHomePreview: View {
    @StateObject private var rooms: RoomBubbleStore
    @StateObject private var chatRooms = ChatRoomStore()
    private let invitesFail: Bool

    init(initialRooms: [Room] = [], invitesFail: Bool = false) {
        _rooms = StateObject(wrappedValue: RoomBubbleStore(rooms: initialRooms))
        self.invitesFail = invitesFail
    }

    var body: some View {
        RoomNavigation(rooms: rooms, chatRooms: chatRooms, addRoom: { rooms.addRoom() },
                       prepareInvite: prepareInvite,
                       deleteRoom: { id in
                           chatRooms.clear(id)
                           rooms.removeRoom(id)
                       })
    }

    private func prepareInvite(_ id: UUID) async {
        guard chatRooms.state(for: id) == .creatingInvite,
              let room = rooms.rooms.first(where: { $0.id == id }) else { return }
        try? await Task.sleep(for: .seconds(1.5))
        if invitesFail {
            chatRooms.report(.invite, for: room)
            return
        }
        chatRooms.setState(.invite(InviteLink.shareURL(for: "https://smp.example/i#demo-\(id.uuidString.prefix(8))")),
                           for: id)
        Task {
            try? await Task.sleep(for: .seconds(4))
            guard case .invite = chatRooms.state(for: id) else { return }
            chatRooms.setState(.connecting, for: id)
            try? await Task.sleep(for: .seconds(2))
            if chatRooms.states[id] == .connecting { chatRooms.setState(.ready, for: id) }
        }
    }
}

#endif
