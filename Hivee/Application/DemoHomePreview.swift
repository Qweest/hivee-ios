#if os(iOS) && DEBUG
import SwiftUI

/// Session-only rooms for previews, with the real Home and room navigation. No engine or
/// persistence: invite links are made up after a short delay (or fail when asked to), a made-up
/// partner joins a few seconds after a link appears and replies to each message, and a message
/// containing "fail" fails to send.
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
                       },
                       messageActions: messageActions)
    }

    private func messageActions(_ id: UUID) -> MessageActions {
        MessageActions(send: { text in send(text, in: id) },
                       retry: { message in
                           chatRooms.updateConversation(id) { $0.remove(message.id) }
                           send(message.text, in: id)
                       },
                       delete: { message in chatRooms.updateConversation(id) { $0.remove(message.id) } })
    }

    private func send(_ text: String, in id: UUID) {
        let message = ChatMessage.local(text: text)
        chatRooms.updateConversation(id) { $0.append(message) }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            guard !text.localizedCaseInsensitiveContains("fail") else {
                chatRooms.updateConversation(id) { $0.markFailed(message.id) }
                return
            }
            let itemID = Int64.random(in: 1...Int64.max / 2)
            chatRooms.updateConversation(id) {
                $0.resolve(message.id, with: .stored(itemID: itemID, isOutgoing: true, text: text, date: message.date))
            }
            try? await Task.sleep(for: .seconds(1.5))
            chatRooms.updateConversation(id) {
                $0.apply([.stored(itemID: itemID + 1, isOutgoing: false, text: "You said: \(text)", date: .now)])
            }
        }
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
