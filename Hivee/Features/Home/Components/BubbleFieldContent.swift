#if os(iOS)
import SwiftUI

struct BubbleFieldContent: View {
    let layout: HoneycombLayout
    @ObservedObject var viewport: BubbleViewport
    let canvasSize: CGSize
    let reduceMotion: Bool
    let addRoom: () -> Void

    var body: some View {
        let add = BubbleMetrics.addPresentation(at: layout.addPoint, viewport: viewport.rect,
                                               stickyViewport: viewport.stickyRect)
        ZStack(alignment: .topLeading) {
            ForEach(layout.visible(in: viewport.rect)) { placement in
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
                                   edgeScale: scale, reduceMotion: reduceMotion,
                                   // Room bubbles have no destination; only Add acts.
                                   action: placement.room == nil ? addRoom : nil)
                .opacity(Double(opacity))
                .allowsHitTesting(interactive)
                .accessibilityHidden(!interactive)
                .position(x: point.x, y: point.y)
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
    let reduceMotion: Bool
    let action: (() -> Void)?
    @State private var arrived: Bool

    init(room: Room?, startsAtAdd: Bool, sourceOffset: CGSize, edgeScale: CGFloat,
         reduceMotion: Bool, action: (() -> Void)?) {
        self.room = room
        self.sourceOffset = sourceOffset
        self.edgeScale = edgeScale
        self.reduceMotion = reduceMotion
        self.action = action
        _arrived = State(initialValue: !startsAtAdd || reduceMotion)
    }

    var body: some View {
        RoomBubble(room: room, action: action)
            .scaleEffect(edgeScale)
            .scaleEffect(arrived ? 1 : BubbleAppearance.insertionScale)
            .offset(arrived ? .zero : sourceOffset)
            .animation(reduceMotion ? BubbleAppearance.reducedMotion : BubbleAppearance.insertionSpring,
                       value: arrived)
            .allowsHitTesting(arrived)
            .task {
                guard !arrived else { return }
                // Commit the starting frame before starting the position and scale spring.
                do { try await Task.sleep(nanoseconds: 20_000_000) } catch { return }
                arrived = true
            }
    }
}

#endif
