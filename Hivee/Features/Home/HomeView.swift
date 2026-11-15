#if os(iOS)
import SwiftUI

struct HomeView: View {
    @ObservedObject var rooms: RoomBubbleStore
    /// Unread messages per room, shown as a badge on its bubble.
    var unreadCounts: [UUID: Int] = [:]
    let transitionNamespace: Namespace.ID
    /// The open room, kept rendered as the zoom transition's source.
    var transitionRoomID: UUID? = nil
    let addRoom: () -> Void
    let openRoom: (Room) -> Void
    /// Whether Home can be seen: the bubbles pop in once it is, not behind the startup cover.
    var isRevealed = true
    @State private var intro = HomeIntro.waiting
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            BubbleScrollView(layout: rooms.layout, safeAreaInsets: geometry.safeAreaInsets,
                             transitionNamespace: transitionNamespace, transitionRoomID: transitionRoomID,
                             vanishingRoomIDs: rooms.vanishingRoomIDs, unreadCounts: unreadCounts, intro: intro,
                             reduceMotion: reduceMotion, addRoom: addRoom, openRoom: openRoom)
            .ignoresSafeArea(.container)
        }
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
