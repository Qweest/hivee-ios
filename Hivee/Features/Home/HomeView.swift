#if os(iOS)
import SwiftUI

/// Compared by what it shows, so the chat rooms' frequent changes (messages, transfers, connection
/// stages) skip Home unless its unread counts or open room change. Its own store still updates it.
struct HomeView: View, Equatable {
    @ObservedObject var rooms: RoomBubbleStore
    /// Unread messages per room, shown as a badge on its bubble.
    var unreadCounts: [UUID: Int] = [:]
    let transitionNamespace: Namespace.ID
    /// The open room, kept rendered as the zoom transition's source.
    var transitionRoomID: UUID? = nil
    /// A room Home glides to by itself, such as one about to open from its invite link.
    var focusRoomID: UUID? = nil
    /// Home moves to `focusRoomID` in one step instead of gliding.
    var focusJumps = false
    let addRoom: () -> Void
    let openRoom: (Room) -> Void
    /// A room's delete button was tapped while editing; navigation confirms if the room asks first.
    var deleteRoom: (Room) -> Void = { _ in }
    /// Whether Home can be seen: the bubbles pop in once it is, not behind the startup cover.
    var isRevealed = true
    @State private var intro = HomeIntro.waiting
    /// Editing rooms: started by holding a bubble or the field, every room bubble wobbles until a
    /// tap anywhere on the field ends it. Previews can start in it.
    @State var isEditing = false

    /// Everything but the actions, which only add a room or open the one they are given.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.rooms === rhs.rooms && lhs.unreadCounts == rhs.unreadCounts
            && lhs.transitionNamespace == rhs.transitionNamespace && lhs.transitionRoomID == rhs.transitionRoomID
            && lhs.focusRoomID == rhs.focusRoomID && lhs.focusJumps == rhs.focusJumps && lhs.isRevealed == rhs.isRevealed
    }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        BubbleScrollView(layout: rooms.layout,
                         transitionNamespace: transitionNamespace, transitionRoomID: transitionRoomID,
                         focusRoomID: focusRoomID, focusJumps: focusJumps, vanishingRoomIDs: rooms.vanishingRoomIDs, unreadCounts: unreadCounts, intro: intro,
                         reduceMotion: reduceMotion, isEditing: isEditing,
                         beginEditing: { isEditing = true }, endEditing: { isEditing = false },
                         deleteRoom: deleteRoom, addRoom: addRoom, openRoom: openRoom)
            // All regions, the keyboard's included: a keyboard still up as a room closes must not
            // shorten the field. The controller keeps clear of the window's own insets.
            .ignoresSafeArea()
        // Once per launch: Home stays in place under an open room, so coming back does not replay it.
        .task(id: isRevealed) {
            guard isRevealed, intro == .waiting else { return }
            intro = .playing
            try? await Task.sleep(for: HomeIntro.length)
            intro = .done
        }
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: isEditing, initial: true) { _, editing in rooms.holdsMovesWhileEditing = editing }
        // A room opening by itself, such as from an invite link, ends editing.
        .onChange(of: transitionRoomID) { _, id in
            if id != nil { isEditing = false }
        }
        // Deleting the last room leaves nothing to edit.
        .onChange(of: rooms.layout.placements.contains { $0.room != nil }) { _, hasRooms in
            if !hasRooms { isEditing = false }
        }
    }
}

/// The bubbles popping in when Home is first seen after a launch: hidden while it cannot be seen,
/// then each pops in place, Add first and the rest ring by ring outward.
enum HomeIntro: Equatable {
    case waiting, playing, done

    /// The pause between one ring of bubbles and the next.
    static let ringDelay: TimeInterval = 0.09
    /// Long enough for the farthest visible ring to finish; bubbles that come into view after it
    /// simply appear.
    static let length: Duration = .seconds(1.2)
}

#if DEBUG
#Preview("Empty") {
    DemoHomePreview()
}

#Preview("Seven rooms") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 7))
}

#Preview("Dark / 40 rooms") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 40))
        .preferredColorScheme(.dark)
}

#Preview("Seven rooms / editing") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 7), editing: true)
}

#Preview("Dark / editing / large type") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 7), unread: true, editing: true)
        .preferredColorScheme(.dark)
        .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Seven rooms / unread") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 7), unread: true)
}

#Preview("Seven rooms / invite fails") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 7), invitesFail: true)
}

#Preview("500 rooms / large type") {
    DemoHomePreview(initialRooms: Room.fixtures(count: 500))
        .environment(\.dynamicTypeSize, .accessibility3)
}
#endif
#endif
