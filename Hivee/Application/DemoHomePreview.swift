#if os(iOS) && DEBUG
import SwiftUI

/// Session-only rooms for previews, with the real Home and room navigation. No engine or
/// persistence: invite links are made up after a short delay (or fail when asked to), a made-up
/// partner joins a few seconds after a link appears and replies to each message, and a message
/// containing "fail" fails to send. Each reply counts as unread until it is seen in the room.
/// With `unread`, a few rooms start with unread messages.
struct DemoHomePreview: View {
    @StateObject private var rooms: RoomBubbleStore
    @StateObject private var chatRooms = ChatRoomStore()
    private let invitesFail: Bool
    private let unread: Bool

    init(initialRooms: [Room] = [], invitesFail: Bool = false, unread: Bool = false) {
        _rooms = StateObject(wrappedValue: RoomBubbleStore(rooms: initialRooms))
        self.invitesFail = invitesFail
        self.unread = unread
    }

    var body: some View {
        RoomNavigation(rooms: rooms, chatRooms: chatRooms, addRoom: { rooms.addRoom() },
                       prepareInvite: prepareInvite,
                       deleteRoom: { id in
                           chatRooms.clear(id)
                           rooms.removeRoom(id)
                       },
                       messageActions: messageActions)
            .onAppear {
                guard unread else { return }
                for (room, count) in zip(rooms.rooms, [1, 12, 0, 150]) { chatRooms.setUnread(count, for: room.id) }
            }
    }

    private func messageActions(_ id: UUID) -> MessageActions {
        MessageActions(send: { text in send(text, in: id) },
                       retry: { message in
                           chatRooms.updateConversation(id) { $0.remove(message.id) }
                           send(message.text, in: id)
                       },
                       delete: { message in
                           chatRooms.updateConversation(id) {
                               $0.remove(message.id)
                               if let itemID = message.itemID { $0.finishDeleting(itemID) }
                           }
                       },
                       seen: { messages in
                           chatRooms.setUnread(chatRooms.unreadCount(for: id) - messages.count, for: id)
                       })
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
            chatRooms.setUnread(chatRooms.unreadCount(for: id) + 1, for: id)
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

/// Made-up conversations for previews: alternating senders, short and wrapping messages, and
/// the last one failed.
enum DemoMessages {
    private static let lines = [
        "Hey! Is this the room?", "Yes, welcome 👋", "It's just us two in here",
        "Nice and quiet. Did you see the photos from the weekend? The light by the lake was unreal, I still can't believe how it turned out.",
        "Not yet, send them over", "Will do tonight", "Also, are we still on for Thursday?",
        "Thursday works. Same place as last time, or somewhere new? I'm open to anything as long as there's good coffee.",
        "Same place 😄", "Perfect",
    ]
    private static let failedLine = "This one didn't go through"

    static func conversation(count: Int = lines.count + 1) -> [ChatMessage] {
        let start = Date(timeIntervalSince1970: 1_794_564_000)
        return (0..<count).map { index in
            let isLast = index == count - 1 && count > 1
            return .stored(itemID: Int64(index), isOutgoing: isLast || index % 3 != 1,
                           text: isLast ? failedLine : lines[index % lines.count],
                           date: start.addingTimeInterval(Double(index) * 60), isFailed: isLast)
        }
    }
}

#endif
