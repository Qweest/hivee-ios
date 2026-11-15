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
                let point = placement.room == nil ? add.point : BubbleMetrics.displayPoint(placement.point, viewport: viewport.rect)
                let scale = placement.room == nil ? add.scale : BubbleMetrics.scale(at: placement.point, viewport: viewport.rect)
                let opacity = placement.room == nil ? add.opacity : BubbleMetrics.opacity(at: placement.point, viewport: viewport.rect)
                let interactive = placement.room == nil || scale >= BubbleMetrics.minimumInteractiveScale
                    && opacity >= BubbleMetrics.minimumInteractiveOpacity
                EmergingRoomBubble(room: placement.room,
                                   startsAtAdd: placement.room?.id == layout.insertedRoomID && placement.room != nil,
                                   sourceOffset: CGSize(
                                    width: add.point.x - point.x,
                                    height: add.point.y - point.y),
                                   edgeScale: scale,
                                   vanishing: placement.room.map { vanishingRoomIDs.contains($0.id) } ?? false,
                                   unreadCount: placement.room.flatMap { unreadCounts[$0.id] } ?? 0,
                                   introDelay: intro == .done ? nil : Double(placement.cell.ringFromCenter) * HomeIntro.ringDelay,
                                   introPlays: intro == .playing,
                                   transitionNamespace: reduceMotion ? nil : transitionNamespace,
                                   reduceMotion: reduceMotion) {
                    if let room = placement.room { openRoom(room) } else { addRoom() }
                }
                .opacity(Double(opacity))
                .allowsHitTesting(interactive)
                .accessibilityHidden(!interactive)
                .position(x: point.x, y: point.y)
                // Deleted bubbles have already shrunk away before they leave the layout.
                .transition(.identity)
                .zIndex(placement.room == nil ? 2 : (placement.room?.id == layout.insertedRoomID ? 1 : 0))
            }
        }
        .frame(width: 0, height: 0, alignment: .topLeading)
        .animation(reduceMotion ? BubbleAppearance.reducedMotion : BubbleAppearance.layoutSpring, value: layout.revision)
        .frame(width: canvasSize.width, height: canvasSize.height)
    }
}

/// Explicit appearance state survives hosting-controller updates and rapid additions.
private struct EmergingRoomBubble: View {
    let room: Room?
    let sourceOffset: CGSize
    let edgeScale: CGFloat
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

    init(room: Room?, startsAtAdd: Bool, sourceOffset: CGSize, edgeScale: CGFloat, vanishing: Bool, unreadCount: Int,
         introDelay: TimeInterval?, introPlays: Bool,
         transitionNamespace: Namespace.ID?, reduceMotion: Bool, action: @escaping () -> Void) {
        self.room = room
        self.sourceOffset = sourceOffset
        self.edgeScale = edgeScale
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

    var body: some View {
        RoomBubble(room: room, unreadCount: unreadCount, transitionNamespace: transitionNamespace, action: action)
            .scaleEffect(edgeScale)
            .scaleEffect(arrived ? 1 : BubbleAppearance.insertionScale)
            .offset(arrived ? .zero : sourceOffset)
            .animation(reduceMotion ? BubbleAppearance.reducedMotion : BubbleAppearance.insertionSpring,
                       value: arrived)
            // Deletion: shrink toward the bubble's center (Reduce Motion fades only).
            .scaleEffect(vanishing && !reduceMotion ? 0.01 : 1)
            .opacity(vanishing ? 0 : 1)
            .animation(reduceMotion ? BubbleAppearance.reducedMotion : BubbleAppearance.vanish, value: vanishing)
            // Launch intro: pops in place from nothing with a bounce (Reduce Motion fades in).
            .scaleEffect(isIntroduced || reduceMotion ? 1 : 0.01)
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
                do { try await Task.sleep(nanoseconds: 20_000_000) } catch { return }
                arrived = true
            }
    }
}

#endif
