import XCTest
@testable import RoomBubbleGeometry

/// Bubbles join and leave Home's field without a transition, so a bubble springs to its new cell only
/// if it is rendered both before and after a layout change; otherwise it blinks out at its old cell or
/// pops in at its new one. Home renders the bubbles drawn within `BubbleMetrics.renderMargin` of the
/// screen.
final class RenderMarginTests: XCTestCase {
    /// Small and large phones, portrait and landscape, and an iPad: each needs a few points more or less.
    private static let screens = [CGSize(width: 375, height: 667), CGSize(width: 402, height: 874),
                                  CGSize(width: 956, height: 440), CGSize(width: 1032, height: 1376)]
    /// The unread badge as `RoomBubble` draws it: centered on the rim at `BubbleMetrics.badgeOffset` and
    /// sized for "99+" at the default text size: 29 wide in subheadline semibold, 7 padding each side, at
    /// least 28 tall, and a 3 ring all round.
    private static let badgeOffset = BubbleMetrics.badgeOffset
    private static let badgeSize = CGSize(width: 29 + 2 * 7 + 2 * 3, height: 28 + 2 * 3)
    /// How far outside the screen a bubble's center can be drawn while some of it still shows: its
    /// badge reaches furthest toward the screen, at the smallest scale.
    private static let showingReach = (max(badgeOffset.width + badgeSize.width / 2, -badgeOffset.height + badgeSize.height / 2))
        * BubbleMetrics.minimumScale + 1
    /// The least share of its distance from the middle a bubble is drawn at, after edge compression.
    private static let leastKept = 1 - (1 - BubbleMetrics.minimumScale) * BubbleMetrics.compressionStrength

    /// Every change one step makes (adding a room, deleting any room, moving any room next to Add),
    /// with the camera wherever it needs the most margin. The new room and the room moving next to
    /// Add stay rendered through the layout's own ids, so the margin is for the neighbors they push.
    func testEveryBubbleThatShowsSpringsThroughOneLayoutChange() {
        var layout = HoneycombLayout(rooms: [])
        for room in Room.fixtures(count: 100) { layout = layout.inserting(room) }
        let cells = layout.roomCells
        let newRoom = Room(id: UUID(), createdAt: .distantFuture, name: "New", emoji: "🍋", paletteIndex: 0)
        var changes = [("adding a room", layout.inserting(newRoom))]
        for room in layout.placements.compactMap(\.room) {
            changes.append(("deleting \(room.name)", layout.removing(room.id)))
            if cells[room.id]!.ringFromCenter > 1 {
                changes.append(("moving \(room.name) next to Add", layout.movingToCenter(room.id)))
            }
        }
        for size in Self.screens {
            let bounds = layout.cameraBounds(viewportSize: size)
            for (name, changed) in changes {
                for placement in changed.placements {
                    guard let room = placement.room, let old = cells[room.id], old != placement.cell,
                          room.id != changed.insertedRoomID, !changed.movedRoomIDs.contains(room.id),
                          let screen = Self.mostDemandingScreen(size, within: bounds, from: old.point, to: placement.point)
                    else { continue }
                    XCTAssertTrue(layout.visible(in: screen).contains { $0.room?.id == room.id }
                                  && changed.visible(in: screen).contains { $0.room?.id == room.id },
                                  "\(name), \(Int(size.width))×\(Int(size.height)): \(room.name) shows but isn't rendered on both sides")
                }
            }
        }
    }

    /// The camera, within its bounds, where a bubble moving between two points needs the most margin:
    /// one end shows on screen and the other is drawn as far outside it as it gets. Nil if neither shows.
    private static func mostDemandingScreen(_ size: CGSize, within bounds: CGRect, from: CGPoint, to: CGPoint) -> CGRect? {
        func screen(at camera: CGPoint) -> CGRect {
            CGRect(x: camera.x - size.width / 2, y: camera.y - size.height / 2, width: size.width, height: size.height)
        }
        var best: (need: CGFloat, camera: CGPoint)?
        func consider(_ camera: CGPoint) {
            let screen = screen(at: camera)
            // Drawing only pulls bubbles toward the middle, so these are both drawn on screen.
            if screen.contains(from) && screen.contains(to) { return }
            let a = overhang(from, on: screen), b = overhang(to, on: screen)
            guard max(a, b) > best?.need ?? 0, min(a, b) < showingReach,
                  (a < showingReach && shows(from, on: screen)) || (b < showingReach && shows(to, on: screen)) else { return }
            best = (max(a, b), camera)
        }
        // An end that shows is within this reach of the camera.
        let reach = CGSize(width: (size.width / 2 + showingReach) / leastKept, height: (size.height / 2 + showingReach) / leastKept)
        let step = BubbleMetrics.pitch / 4
        for y in stride(from: max(bounds.minY, min(from.y, to.y) - reach.height), through: min(bounds.maxY, max(from.y, to.y) + reach.height), by: step) {
            for x in stride(from: max(bounds.minX, min(from.x, to.x) - reach.width), through: min(bounds.maxX, max(from.x, to.x) + reach.width), by: step) {
                consider(CGPoint(x: x, y: y))
            }
        }
        // Then closer in around the most demanding camera, twice.
        for (radius, fine) in [(step / 2, CGFloat(4)), (4, 0.5)] {
            guard let center = best?.camera else { return nil }
            for dy in stride(from: -radius, through: radius, by: fine) {
                for dx in stride(from: -radius, through: radius, by: fine) {
                    consider(CGPoint(x: min(bounds.maxX, max(bounds.minX, center.x + dx)),
                                     y: min(bounds.maxY, max(bounds.minY, center.y + dy))))
                }
            }
        }
        return best.map { screen(at: $0.camera) }
    }

    /// Whether any of the bubble (its circle at its edge scale, or its unread badge) is on screen.
    private static func shows(_ world: CGPoint, on screen: CGRect) -> Bool {
        let center = BubbleMetrics.displayPoint(world, viewport: screen)
        let scale = BubbleMetrics.scale(at: world, viewport: screen)
        let nearest = CGPoint(x: min(max(center.x, screen.minX), screen.maxX), y: min(max(center.y, screen.minY), screen.maxY))
        if hypot(center.x - nearest.x, center.y - nearest.y) < BubbleMetrics.diameter / 2 * scale { return true }
        let badge = CGRect(x: center.x + (badgeOffset.width - badgeSize.width / 2) * scale,
                           y: center.y + (badgeOffset.height - badgeSize.height / 2) * scale,
                           width: badgeSize.width * scale, height: badgeSize.height * scale)
        return badge.intersects(screen)
    }

    /// How far outside the screen a bubble's center is drawn, along either axis; zero on screen.
    private static func overhang(_ world: CGPoint, on screen: CGRect) -> CGFloat {
        let p = BubbleMetrics.displayPoint(world, viewport: screen)
        return max(0, screen.minX - p.x, p.x - screen.maxX, screen.minY - p.y, p.y - screen.maxY)
    }
}