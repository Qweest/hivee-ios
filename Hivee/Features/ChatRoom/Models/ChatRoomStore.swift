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

/// Presentation state shared by the chat room screens. The running app's room service and the
/// demo previews write it; navigation and the room screen read it.
final class ChatRoomStore: ObservableObject {
    @Published private(set) var states: [UUID: RoomConnectionState] = [:]
    /// The latest problem; navigation takes it and clears it.
    @Published var problem: RoomProblem?
    /// A room to open without a tap, such as one just created from an invite link.
    @Published var roomToOpen: UUID?

    func state(for id: UUID) -> RoomConnectionState {
        states[id] ?? .creatingInvite
    }

    func setState(_ state: RoomConnectionState, for id: UUID) {
        if states[id] != state { states[id] = state }
    }

    func clear(_ id: UUID) {
        states[id] = nil
    }

    func report(_ kind: RoomProblem.Kind, for room: Room) {
        problem = RoomProblem(room: room, kind: kind)
    }
}
#endif
