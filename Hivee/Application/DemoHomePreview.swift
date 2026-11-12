#if os(iOS) && DEBUG
import SwiftUI

/// Session-only rooms for previews, with the real Home and room navigation. No engine or
/// persistence: invite links are made up after a short delay, or fail when asked to.
struct DemoHomePreview: View {
    @StateObject private var rooms: RoomBubbleStore
    @State private var invites: [UUID: URL] = [:]
    private let invitesFail: Bool

    init(initialRooms: [Room] = [], invitesFail: Bool = false) {
        _rooms = StateObject(wrappedValue: RoomBubbleStore(rooms: initialRooms))
        self.invitesFail = invitesFail
    }

    var body: some View {
        RoomNavigation(rooms: rooms, addRoom: { rooms.addRoom() },
                       inviteURL: { invites[$0] }, createInvite: createInvite,
                       deleteRoom: { id in
                           invites[id] = nil
                           rooms.removeRoom(id)
                       })
    }

    private func createInvite(_ id: UUID) async throws -> URL {
        try await Task.sleep(for: .seconds(1.5))
        if invitesFail { throw EngineFailure.unavailable }
        let url = InviteLink.shareURL(for: "https://smp.example/i#demo-\(id.uuidString.prefix(8))")
        invites[id] = url
        return url
    }
}

#endif
