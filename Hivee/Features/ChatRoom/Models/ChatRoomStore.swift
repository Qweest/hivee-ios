#if os(iOS)
import Combine
import Foundation

/// What a chat room shows about its connection.
enum RoomConnectionState: Equatable {
    /// No invite yet: the room asks for one when it opens.
    case creatingInvite
    case invite(URL)
    /// Someone is joining, or this device is joining someone: both sides wait.
    case connecting
    case ready
    /// The other person deleted the room: the composer gives way to the empty-room footer.
    case left
}

/// Something that went wrong in the background, to explain with an alert.
struct RoomProblem: Identifiable, Equatable {
    enum Kind: Equatable {
        /// The invite link could not be created. Only shown while the room is open.
        case invite
        /// Joining from a link failed; the room has been removed.
        case join
        /// The engine refused a deletion; the room is back on Home.
        case delete
    }

    let id = UUID()
    let room: Room
    let kind: Kind
}

/// What the room screen can do with its messages; the running app and the demo previews each
/// provide their own.
struct MessageActions {
    /// Loads the room's latest messages; called when a ready room appears.
    var load: () async -> Void = {}
    /// Sends a message and returns its id on screen.
    var send: (String) -> String? = { _ in nil }
    /// Removes a failed message and sends its text again.
    var retry: (ChatMessage) -> Void = { _ in }
    /// Deletes a message from this device only.
    var delete: (ChatMessage) -> Void = { _ in }
    /// Deletes every message in the room, and their files, from this device only.
    var clear: () -> Void = {}
    /// Messages from the other person that have just been seen: they no longer count as unread.
    var seen: ([ChatMessage]) -> Void = { _ in }
    /// Sends files picked from the Files app, one message each, and returns their ids on screen.
    var sendFiles: ([PickedFile]) -> [String] = { _ in [] }
    /// Downloads a file the other person sent.
    var download: (ChatMessage) -> Void = { _ in }
    /// Sends photos picked from the library, already compressed, one message each, and returns
    /// their ids on screen.
    var sendPhotos: ([PickedPhoto]) -> [String] = { _ in [] }
    /// Sends videos picked from the library, already compressed, one message each, and returns
    /// their ids on screen.
    var sendVideos: ([PickedVideo]) -> [String] = { _ in [] }
    /// Sends a voice message just recorded and returns its id on screen.
    var sendVoice: (PickedVoice) -> String? = { _ in nil }
}

/// A voice message to send: its audio file (AAC in an M4A file), and its length in whole seconds.
/// A recording just made is a temporary file, which sending moves into Hivee's storage; a retried
/// one is a failed message's file there, which is copied.
struct PickedVoice: Equatable, Sendable {
    let url: URL
    let duration: Int
}

/// A file picked to send: where the picker left it, with its name and size. The picker's location
/// is only readable while its security scope is open.
struct PickedFile: Equatable, Sendable {
    let url: URL
    let name: String
    let size: Int64
}

/// A photo picked to send, compressed for sending: the JPEG to send, a small preview of it to
/// carry inline, and its proportions.
struct PickedPhoto: Equatable, Sendable {
    let data: Data
    let preview: Data
    let aspectRatio: Double
}

/// A video to send, compressed for sending: where the compressed copy is, a frame from it as its
/// preview, its proportions and its length in whole seconds. A video just picked or taken is a
/// temporary copy, which sending moves into Hivee's storage; a retried one is a failed message's
/// file there, which is copied.
struct PickedVideo: Equatable, Sendable {
    let url: URL
    let preview: Data
    let aspectRatio: Double
    let duration: Int
}

/// Presentation state shared by the chat room screens. The running app's room service and the
/// demo previews write it; navigation and the room screen read it.
final class ChatRoomStore: ObservableObject {
    @Published private(set) var states: [UUID: RoomConnectionState] = [:]
    /// The latest problem; navigation takes it and clears it.
    @Published var problem: RoomProblem?
    /// A room to open without a tap, such as one just created from an invite link.
    @Published var roomToOpen: UUID?
    /// A room to show at once, without Home settling on it first, as when a notification is tapped.
    @Published var roomToShow: UUID?
    /// Messages of the rooms opened since launch; a room without an entry has not loaded yet.
    @Published private(set) var conversations: [UUID: Conversation] = [:]
    /// Unread messages per room, as Home's bubbles show them. Rooms without any are left out.
    @Published private(set) var unreadCounts: [UUID: Int] = [:]
    /// The room on screen, set by navigation. Its messages count as read as they are seen.
    @Published var openRoomID: UUID?
    /// Rooms whose messages in memory may be missing some: those that arrived while the engine was
    /// suspended, or everything, while a room loads for the first time. A room opened in that state
    /// keeps its list hidden until the load is done, so it opens once, at what is new.
    @Published private(set) var outdatedRooms: Set<UUID> = []

    func markOutdated(_ ids: some Sequence<UUID>) {
        let marked = outdatedRooms.union(ids)
        if marked != outdatedRooms { outdatedRooms = marked }
    }

    func markCurrent(_ id: UUID) {
        if outdatedRooms.contains(id) { outdatedRooms.remove(id) }
    }

    func isOutdated(_ id: UUID) -> Bool { outdatedRooms.contains(id) }

    func state(for id: UUID) -> RoomConnectionState {
        states[id] ?? .creatingInvite
    }

    func setState(_ state: RoomConnectionState, for id: UUID) {
        if states[id] != state { states[id] = state }
    }

    func clear(_ id: UUID) {
        states[id] = nil
        conversations[id] = nil
        unreadCounts[id] = nil
    }

    func unreadCount(for id: UUID) -> Int {
        unreadCounts[id] ?? 0
    }

    func setUnread(_ count: Int, for id: UUID) {
        let count = max(0, count)
        guard unreadCount(for: id) != count else { return }
        unreadCounts[id] = count == 0 ? nil : count
    }

    /// Replaces every room's count, as when re-reading them all from the engine.
    /// Sends after every complete read of the engine's counts, changed or not, so the app icon's
    /// badge is corrected even when the rooms' counts stay the same.
    let unreadCountsRead = PassthroughSubject<Void, Never>()

    func setUnreadCounts(_ counts: [UUID: Int]) {
        let counts = counts.filter { $0.value > 0 }
        if unreadCounts != counts { unreadCounts = counts }
        unreadCountsRead.send()
    }

    func messages(for id: UUID) -> [ChatMessage] {
        conversations[id]?.messages ?? []
    }

    func newMessageCount(for id: UUID) -> Int {
        conversations[id]?.newMessageCount ?? 0
    }

    func hasConversation(_ id: UUID) -> Bool {
        conversations[id] != nil
    }

    /// Changes a room's messages, starting an empty conversation if it has none.
    func updateConversation(_ id: UUID, _ change: (inout Conversation) -> Void) {
        var conversation = conversations[id] ?? Conversation()
        change(&conversation)
        if conversations[id] != conversation { conversations[id] = conversation }
    }

    func report(_ kind: RoomProblem.Kind, for room: Room) {
        problem = RoomProblem(room: room, kind: kind)
    }
}
#endif
