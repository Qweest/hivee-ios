#if os(iOS)
import SwiftUI

struct BubbleFieldContent: View {
    let layout: HoneycombLayout
    @ObservedObject var viewport: BubbleViewport
    let canvasSize: CGSize
    let transitionNamespace: Namespace.ID
    let transitionRoomID: UUID?
    let openRoom: (Room) -> Void
    let reduceMotion: Bool
    let addRoom: () -> Void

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
                                   edgeScale: scale, transitionNamespace: transitionNamespace,
                                   reduceMotion: reduceMotion) {
                    if let room = placement.room { openRoom(room) } else { addRoom() }
                }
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

private extension View {
    @ViewBuilder
    func roomTransitionSource(_ room: Room?, namespace: Namespace.ID,
                              colorScheme: ColorScheme, enabled: Bool) -> some View {
        if #available(iOS 18, *), enabled, let room {
            matchedTransitionSource(id: room.id, in: namespace) { source in
                source
                    .background(BubbleAppearance.color(index: room.paletteIndex, dark: colorScheme == .dark))
                    .clipShape(RoundedRectangle(cornerRadius: BubbleMetrics.diameter / 2, style: .circular))
            }
        } else {
            self
        }
    }
}

/// Explicit appearance state survives hosting-controller updates and rapid additions.
private struct EmergingRoomBubble: View {
    @Environment(\.colorScheme) private var colorScheme
    let room: Room?
    let sourceOffset: CGSize
    let edgeScale: CGFloat
    let transitionNamespace: Namespace.ID
    let reduceMotion: Bool
    let action: () -> Void
    @State private var arrived: Bool

    init(room: Room?, startsAtAdd: Bool, sourceOffset: CGSize,
         edgeScale: CGFloat, transitionNamespace: Namespace.ID,
         reduceMotion: Bool, action: @escaping () -> Void) {
        self.room = room
        self.sourceOffset = sourceOffset
        self.edgeScale = edgeScale
        self.transitionNamespace = transitionNamespace
        self.reduceMotion = reduceMotion
        self.action = action
        _arrived = State(initialValue: !startsAtAdd || reduceMotion)
    }

    var body: some View {
        RoomBubble(room: room, action: action)
            .roomTransitionSource(room, namespace: transitionNamespace,
                                  colorScheme: colorScheme, enabled: !reduceMotion)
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
