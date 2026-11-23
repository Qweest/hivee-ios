#if os(iOS)
import SwiftUI

struct BubbleFieldContent: View {
    let layout: HoneycombLayout
    @ObservedObject var viewport: BubbleViewport
    let canvasSize: CGSize
    let transitionNamespace: Namespace.ID
    /// The open room; its bubble stays rendered so the zoom transition can return to it.
    let transitionRoomID: UUID?
    let vanishingRoomIDs: Set<UUID>
    let unreadCounts: [UUID: Int]
    let intro: HomeIntro
    let reduceMotion: Bool
    let addRoom: () -> Void
    let openRoom: (Room) -> Void

    var body: some View {
        let add = BubbleMetrics.addPresentation(at: layout.addPoint, viewport: viewport.rect,
                                               stickyViewport: viewport.stickyRect)
        ZStack(alignment: .topLeading) {
            ForEach(layout.visible(in: viewport.rect, retainingRoomID: transitionRoomID)) { placement in
                let roomID = placement.room?.id
                let shown = roomID == nil ? add : BubbleMetrics.presentation(at: placement.point, viewport: viewport.rect)
                let interactive = roomID == nil || shown.scale >= BubbleMetrics.minimumInteractiveScale
                let startsAtAdd = roomID != nil && roomID == layout.insertedRoomID
                EmergingRoomBubble(room: placement.room,
                                   startsAtAdd: startsAtAdd,
                                   // Only a new room travels from Add; it is in the bubble's own units,
                                   // since the edge scale (never below 0.5) is applied around it.
                                   sourceOffset: startsAtAdd ? CGSize(width: (add.point.x - shown.point.x) / shown.scale,
                                                                      height: (add.point.y - shown.point.y) / shown.scale) : .zero,
                                   vanishing: placement.room.map { vanishingRoomIDs.contains($0.id) } ?? false,
                                   unreadCount: placement.room.flatMap { unreadCounts[$0.id] } ?? 0,
                                   introDelay: intro == .done ? nil : Double(placement.cell.ringFromCenter) * HomeIntro.ringDelay,
                                   introPlays: intro == .playing,
                                   // The open room keeps its source under Reduce Motion too, in case
                                   // the setting changed after it zoomed open.
                                   transitionNamespace: reduceMotion && placement.room?.id != transitionRoomID
                                       ? nil : transitionNamespace,
                                   reduceMotion: reduceMotion) {
                    if let room = placement.room { openRoom(room) } else { addRoom() }
                }
                // Compared without the values below, so a scroll frame only moves, scales and fades
                // each bubble rather than rebuilding it.
                .equatable()
                .scaleEffect(shown.scale)
                .opacity(Double(shown.opacity))
                .allowsHitTesting(interactive)
                .accessibilityHidden(!interactive)
                .position(x: shown.point.x, y: shown.point.y)
                // Deleted bubbles have already shrunk away before they leave the layout.
                .transition(.identity)
                .zIndex(roomID.map { $0 == layout.insertedRoomID || layout.movedRoomIDs.contains($0) ? 1 : 0 } ?? 2)
            }
        }
        .frame(width: 0, height: 0, alignment: .topLeading)
        .animation(reduceMotion ? BubbleAppearance.reducedMotion : BubbleAppearance.layoutSpring, value: layout.revision)
        .frame(width: canvasSize.width, height: canvasSize.height)
    }
}

/// Explicit appearance state survives hosting-controller updates and rapid additions.
private struct EmergingRoomBubble: View, Equatable {
    let room: Room?
    let startsAtAdd: Bool
    let sourceOffset: CGSize
    /// The room was deleted; the bubble shrinks (or, with Reduce Motion, fades) in place.
    let vanishing: Bool
    let unreadCount: Int
    /// While Home's intro is not over: how long after it starts this bubble pops in.
    let introDelay: TimeInterval?
    let introPlays: Bool
    let transitionNamespace: Namespace.ID?
    let reduceMotion: Bool
    let action: () -> Void
    @State private var arrived: Bool
    /// Popped in for the intro, or never part of it.
    @State private var isIntroduced: Bool

    init(room: Room?, startsAtAdd: Bool, sourceOffset: CGSize, vanishing: Bool, unreadCount: Int,
         introDelay: TimeInterval?, introPlays: Bool,
         transitionNamespace: Namespace.ID?, reduceMotion: Bool, action: @escaping () -> Void) {
        self.room = room
        self.startsAtAdd = startsAtAdd
        self.sourceOffset = sourceOffset
        self.vanishing = vanishing
        self.unreadCount = unreadCount
        self.introDelay = introDelay
        self.introPlays = introPlays
        _isIntroduced = State(initialValue: introDelay == nil)
        self.transitionNamespace = transitionNamespace
        self.reduceMotion = reduceMotion
        self.action = action
        _arrived = State(initialValue: !startsAtAdd || reduceMotion)
    }

    /// Everything it shows except its action, which only opens its own room or adds one, and its
    /// travel offset, which is read only for the first frame after it is added: the offset changes
    /// with every scroll frame while the room is the newest, and comparing it rebuilt the bubble each time.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.room == rhs.room && lhs.startsAtAdd == rhs.startsAtAdd
            && lhs.vanishing == rhs.vanishing && lhs.unreadCount == rhs.unreadCount
            && lhs.introDelay == rhs.introDelay && lhs.introPlays == rhs.introPlays
            && lhs.transitionNamespace == rhs.transitionNamespace && lhs.reduceMotion == rhs.reduceMotion
    }

    var body: some View {
        RoomBubble(room: room, unreadCount: unreadCount, transitionNamespace: transitionNamespace, action: action)
            .equatable()
            .scaleEffect(arrived ? 1 : BubbleAppearance.insertionScale)
            .offset(arrived ? .zero : sourceOffset)
            .animation(reduceMotion ? BubbleAppearance.reducedMotion : BubbleAppearance.insertionSpring,
                       value: arrived)
            // Deletion: shrink toward the bubble's center (Reduce Motion fades only).
            .scaleEffect(vanishing && !reduceMotion ? BubbleAppearance.vanishScale : 1)
            .opacity(vanishing ? 0 : 1)
            .animation(reduceMotion ? BubbleAppearance.reducedMotion : BubbleAppearance.vanish, value: vanishing)
            // Launch intro: pops in place from nothing with a bounce (Reduce Motion fades in).
            .scaleEffect(isIntroduced || reduceMotion ? 1 : BubbleAppearance.introStartScale)
            .opacity(reduceMotion && !isIntroduced ? 0 : 1)
            .onChange(of: introPlays, initial: true) { _, plays in
                guard plays, !isIntroduced else { return }
                let animation = reduceMotion ? BubbleAppearance.reducedMotion : BubbleAppearance.insertionSpring
                withAnimation(animation.delay(reduceMotion ? 0 : introDelay ?? 0)) { isIntroduced = true }
            }
            .allowsHitTesting(arrived && !vanishing)
            .accessibilityHidden(vanishing)
            .task {
                guard !arrived else { return }
                // Commit the starting frame before starting the position and scale spring.
                do { try await Task.sleep(for: BubbleAppearance.arrivalCommitDelay) } catch { return }
                arrived = true
            }
    }
}

#endif
