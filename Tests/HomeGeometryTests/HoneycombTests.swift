import XCTest
@testable import RoomBubbleGeometry

final class HoneycombTests: XCTestCase {
    func testARoomKeepsItsDetailsThroughLaterInsertions() {
        let room = Room.fixtures(count: 1)[0].edited(name: "Kitchen", emoji: "🦊", paletteIndex: 7)
        var layout = HoneycombLayout(rooms: [])
        layout = layout.inserting(room)
        for next in Room.fixtures(count: 40).dropFirst() { layout = layout.inserting(next) }
        XCTAssertEqual(layout.placements.first { $0.room?.id == room.id }?.room, room)
    }

    func testEditingARoomKeepsItsPlaceAndOnlyMovesTheDetailsVersion() {
        let rooms = Room.fixtures(count: 7)
        let layout = HoneycombLayout(rooms: rooms).inserting(Room.fixtures(count: 8)[7])
        let edited = rooms[3].edited(name: "Kitchen", paletteIndex: 5)
        let changed = layout.replacing(edited)
        XCTAssertEqual(changed.placements.map(\.cell), layout.placements.map(\.cell))
        XCTAssertEqual(changed.placements.first { $0.room?.id == edited.id }?.room, edited)
        // No layout spring, the newest room stays the newest, and the next room goes where it would have.
        XCTAssertEqual(changed.revision, layout.revision)
        XCTAssertEqual(changed.detailsVersion, layout.detailsVersion + 1)
        XCTAssertEqual(changed.insertedRoomID, layout.insertedRoomID)
        let next = Room.fixtures(count: 9)[8]
        XCTAssertEqual(changed.inserting(next).placements.map(\.cell), layout.inserting(next).placements.map(\.cell))
        XCTAssertEqual(edited.emoji, rooms[3].emoji)
        XCTAssertEqual(edited.createdAt, rooms[3].createdAt)
    }

    func testSavedCellsRestoreTheFieldExactlyAsItWasLeft() {
        let rooms = Room.fixtures(count: 30)
        var layout = HoneycombLayout(rooms: [])
        for room in rooms { layout = layout.inserting(room) }
        for id in [rooms[3].id, rooms[17].id, rooms[25].id] { layout = layout.removing(id) }
        let remaining = layout.placements.compactMap(\.room)
        let restored = HoneycombLayout(rooms: remaining.shuffled(), savedCells: layout.roomCells)
        XCTAssertEqual(restored.roomCells, layout.roomCells)
        // A new room still lands next to Add, and every room off its one chain keeps its cell.
        let next = Room.fixtures(count: 31)[30]
        let grown = restored.inserting(next).roomCells
        XCTAssertEqual(grown[next.id]?.ringFromCenter, 1)
        let moved = restored.roomCells.filter { grown[$0.key] != $0.value }
        XCTAssertLessThanOrEqual(moved.count, restored.roomCells.values.map(\.ringFromCenter).max()!)
    }

    func testInvalidSavedCellsFallBackToTheNearestFreeCells() {
        let rooms = Room.fixtures(count: 4)
        let saved: [UUID: HoneycombCell] = [
            rooms[3].id: HoneycombCell(q: 1, r: 0),
            rooms[2].id: HoneycombCell(q: 1, r: 0),   // already taken by a newer room
            rooms[1].id: HoneycombCell(q: 0, r: 0),   // Add's cell
            rooms[0].id: HoneycombCell(q: 40, r: 0),  // further out than four rooms can reach
        ]
        let layout = HoneycombLayout(rooms: rooms, savedCells: saved)
        let cells = layout.placements.map(\.cell)
        XCTAssertEqual(Set(cells).count, cells.count)
        XCTAssertEqual(layout.roomCells[rooms[3].id], HoneycombCell(q: 1, r: 0))
        XCTAssertTrue(layout.placements.compactMap { $0.room == nil ? nil : $0.cell }.allSatisfy { $0.ringFromCenter == 1 })
        // Unplaced rooms fill the nearest free cells newest first, as with nothing saved.
        let fresh = HoneycombLayout(rooms: Array(rooms.prefix(3)))
        let free = HoneycombLayout.cells(count: 5).filter { $0 != HoneycombLayout.centerCell && $0 != HoneycombCell(q: 1, r: 0) }
        XCTAssertEqual(layout.roomCells[rooms[2].id], free[0])
        XCTAssertEqual(layout.roomCells[rooms[1].id], free[1])
        XCTAssertEqual(layout.roomCells[rooms[0].id], free[2])
        XCTAssertEqual(HoneycombLayout(rooms: rooms.prefix(3).map { $0 }).roomCells, fresh.roomCells)
    }

    func testCellsAreSavedAsQAndR() throws {
        let data = try JSONEncoder().encode(HoneycombCell(q: 2, r: -1))
        XCTAssertEqual(try JSONSerialization.jsonObject(with: data) as? [String: Int], ["q": 2, "r": -1])
        XCTAssertEqual(try JSONDecoder().decode(HoneycombCell.self, from: data), HoneycombCell(q: 2, r: -1))
    }

    func testARoomWithNewActivityMovesNextToAddAlongTwoChains() {
        let rooms = Room.fixtures(count: 40)
        var layout = HoneycombLayout(rooms: [])
        for room in rooms { layout = layout.inserting(room) }
        let outer = layout.placements.compactMap { $0.room == nil ? nil : $0 }
            .max { $0.cell.ringFromCenter < $1.cell.ringFromCenter }!
        let moved = layout.movingToCenter(outer.room!.id)
        XCTAssertEqual(moved.roomCells[outer.room!.id]?.ringFromCenter, 1)
        XCTAssertEqual(moved.revision, layout.revision + 1)
        XCTAssertEqual(moved.movedRoomID, outer.room!.id)
        XCTAssertEqual(moved.insertedRoomID, layout.insertedRoomID)
        XCTAssertEqual(Set(moved.placements.map(\.cell)).count, moved.placements.count)
        XCTAssertEqual(moved.roomCells.count, rooms.count)
        // Only the room itself, the chain closing its gap and the chain making room near Add move.
        let changed = layout.roomCells.filter { moved.roomCells[$0.key] != $0.value }.count
        XCTAssertLessThanOrEqual(changed, 1 + 2 * outer.cell.ringFromCenter)
        // Moving the newest room is not an insertion any more, so it does not grow from Add again.
        let newest = rooms.last!.id
        let farther = layout.inserting(Room.fixtures(count: 41)[40])
        XCTAssertEqual(farther.movingToCenter(newest).insertedRoomID == newest, false)
    }

    func testAMovedRoomLandsOnItsOwnSideAndTheNextNewRoomGoesElsewhere() {
        var inserted = HoneycombLayout(rooms: [])
        for room in Room.fixtures(count: 100) { inserted = inserted.inserting(room) }
        // A field with gaps left by deletions, as saved and opened again.
        var deleted = HoneycombLayout(rooms: [])
        for room in Room.fixtures(count: 110) { deleted = deleted.inserting(room) }
        for room in Room.fixtures(count: 110) where room.paletteIndex == 4 { deleted = deleted.removing(room.id) }
        let gapped = HoneycombLayout(rooms: deleted.placements.compactMap(\.room), savedCells: deleted.roomCells)
        let next = Room(id: UUID(), createdAt: Date(timeIntervalSince1970: 1_000_000), name: "Next", emoji: "🍋", paletteIndex: 0)
        for (layout, compact) in [(inserted, true), (HoneycombLayout(rooms: Room.fixtures(count: 100)), true), (gapped, false)] {
            for placement in layout.placements where placement.cell.ringFromCenter > 1 {
                let id = placement.room!.id
                let moved = layout.movingToCenter(id)
                let from = placement.point, to = moved.roomCells[id]!.point
                XCTAssertEqual(moved.roomCells[id]?.ringFromCenter, 1)
                // It stays on its own side, so its straight path never takes it under Add.
                XCTAssertGreaterThan(from.x * to.x + from.y * to.y, 0)
                let t = max(0, min(1, (from.x * (from.x - to.x) + from.y * (from.y - to.y))
                    / ((from.x - to.x) * (from.x - to.x) + (from.y - to.y) * (from.y - to.y))))
                XCTAssertGreaterThan(hypot(from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t),
                                     BubbleMetrics.diameter / 2)
                // The next new room turns away from it instead of pushing it straight back out. Where
                // deletions left gaps, it fills the nearest one and can still push it.
                if compact { XCTAssertEqual(moved.inserting(next).roomCells[id]?.ringFromCenter, 1) }
                // Edits keep that turn.
                let edited = moved.replacing(placement.room!.edited(name: "Edited"))
                XCTAssertEqual(edited.inserting(next).placements.map(\.cell), moved.inserting(next).placements.map(\.cell))
            }
        }
    }

    func testNeighborsMovingTogetherBothEndNextToAdd() {
        var layout = HoneycombLayout(rooms: [])
        for room in Room.fixtures(count: 60) { layout = layout.inserting(room) }
        let ringTwo = layout.placements.filter { $0.room != nil && $0.cell.ringFromCenter == 2 }
        var pairs = 0
        for first in ringTwo {
            for second in ringTwo where first.cell.neighbors.contains(second.cell) {
                // Moves wait while a room is open and then apply in order, as one layout change.
                let moved = layout.movingToCenter(first.room!.id).movingToCenter(second.room!.id)
                XCTAssertEqual(moved.roomCells[first.room!.id]?.ringFromCenter, 1)
                XCTAssertEqual(moved.roomCells[second.room!.id]?.ringFromCenter, 1)
                pairs += 1
            }
        }
        XCTAssertEqual(pairs, 24)
    }

    func testRoomsMovingTogetherAllStayDrawnWhileTheyTravel() {
        var layout = HoneycombLayout(rooms: [])
        for room in Room.fixtures(count: 100) { layout = layout.inserting(room) }
        let outer = layout.placements.filter { $0.room != nil && $0.cell.ringFromCenter > 3 }.prefix(3).map { $0.room!.id }
        let moved = layout.movingToCenter(outer)
        XCTAssertEqual(moved.movedRoomIDs, Set(outer))
        XCTAssertEqual(moved.movedRoomID, outer.last)
        XCTAssertEqual(moved.revision, layout.revision + outer.count)
        // Applied one by one, in order, as a single layout change.
        let stepped = outer.reduce(layout) { $0.movingToCenter($1) }
        XCTAssertEqual(moved.placements.map(\.cell), stepped.placements.map(\.cell))
        // From a camera far from Add, every room that moved is still rendered.
        let far = CGRect(x: 3000, y: 3000, width: 402, height: 874)
        let rendered = Set(moved.visible(in: far).compactMap(\.room?.id))
        XCTAssertTrue(Set(outer).isSubset(of: rendered))
        // Rooms already next to Add don't count, and a batch with nothing to move changes nothing.
        let inner = layout.placements.first { $0.cell.ringFromCenter == 1 }!.room!.id
        XCTAssertEqual(layout.movingToCenter([inner]).revision, layout.revision)
        // Any other change ends the travel.
        XCTAssertTrue(moved.inserting(Room.fixtures(count: 101)[100]).movedRoomIDs.isEmpty)
        XCTAssertTrue(moved.removing(outer[0]).movedRoomIDs.isEmpty)
    }

    func testARoomNextToAddStaysWhereItIs() {
        var layout = HoneycombLayout(rooms: [])
        for room in Room.fixtures(count: 20) { layout = layout.inserting(room) }
        let inner = layout.placements.first { $0.room != nil && $0.cell.ringFromCenter == 1 }!.room!.id
        let moved = layout.movingToCenter(inner)
        XCTAssertEqual(moved.roomCells, layout.roomCells)
        XCTAssertEqual(moved.revision, layout.revision)
    }

    func testRoomEmojiCanBeChanged() {
        XCTAssertEqual(Room.fixtures(count: 1)[0].edited(emoji: "🦊").emoji, "🦊")
    }

    func testTypedRoomNamesAreTrimmedCappedAndNeverEmpty() {
        XCTAssertNil(Room.validName(""))
        XCTAssertNil(Room.validName("  \n "))
        XCTAssertEqual(Room.validName("  Kitchen  "), "Kitchen")
        XCTAssertEqual(Room.validName("x"), "x")
        XCTAssertEqual(Room.validName("🍋"), "🍋")
        XCTAssertEqual(Room.validName(String(repeating: "a", count: 60))?.count, Room.maxNameLength)
    }

    func testRoomNamesAreDeterministicAndAvoidUsedCombinations() {
        XCTAssertEqual(Set(RoomNameGenerator.adjectives).count, RoomNameGenerator.adjectives.count)
        XCTAssertEqual(Set(RoomNameGenerator.places).count, RoomNameGenerator.places.count)
        let names = (0..<RoomNameGenerator.combinationCount).map { RoomNameGenerator.name(at: $0) }
        XCTAssertEqual(Set(names).count, RoomNameGenerator.combinationCount)
        let available = names[123]
        XCTAssertEqual(RoomNameGenerator.random(excluding: Set(names).subtracting([available])), available)
        XCTAssertTrue(Set(names).contains(RoomNameGenerator.random(excluding: Set(names))))
        XCTAssertEqual(Room.fixtures(count: 500), Room.fixtures(count: 500))
        let room = Room.random()
        XCTAssertTrue(Set(names).contains(room.name))
    }

    func testNewRoomCanBeExactlyCenteredWithinScrollBounds() {
        var layout = HoneycombLayout(rooms: [])
        for room in Room.fixtures(count: 50) {
            layout = layout.inserting(room)
            let point = layout.placements.first { $0.room?.id == room.id }!.point
            for size in [CGSize(width: 400, height: 880), CGSize(width: 880, height: 400)] {
                let bounds = layout.cameraBounds(viewportSize: size)
                XCTAssertGreaterThanOrEqual(point.x, bounds.minX)
                XCTAssertLessThanOrEqual(point.x, bounds.maxX)
                XCTAssertGreaterThanOrEqual(point.y, bounds.minY)
                XCTAssertLessThanOrEqual(point.y, bounds.maxY)
            }
        }
    }

    func testScreenCenterIsIndependentOfStickySafeArea() {
        let screen = CGRect(x: 0, y: 0, width: 400, height: 880)
        let safe = CGRect(x: 0, y: 110, width: 400, height: 736)
        let center = CGPoint(x: screen.midX, y: screen.midY)
        let add = BubbleMetrics.addPresentation(at: center, viewport: screen, stickyViewport: safe)
        XCTAssertEqual(add.point, center)
        XCTAssertEqual(add.scale, 1)
        XCTAssertEqual(BubbleMetrics.scale(at: center, viewport: screen), 1)
        let top = BubbleMetrics.addPresentation(at: CGPoint(x: 200, y: -2000), viewport: screen, stickyViewport: safe)
        let bottom = BubbleMetrics.addPresentation(at: CGPoint(x: 200, y: 2000), viewport: screen, stickyViewport: safe)
        XCTAssertEqual(top.point.y, safe.minY + BubbleMetrics.stickyAddDiameter / 2 + BubbleMetrics.stickyEdgeGap)
        XCTAssertEqual(bottom.point.y, safe.maxY - BubbleMetrics.stickyAddDiameter / 2 - BubbleMetrics.stickyEdgeGap)
    }

    func testLocalInsertionMovesOnlyOneNeighborChain() {
        var previous = HoneycombLayout(rooms: [])
        let fixtures = Room.fixtures(count: 500)
        for (index, room) in fixtures.enumerated() {
            let next = previous.inserting(room)
            XCTAssertEqual(next.placements.count, index + 2)
            XCTAssertEqual(Set(next.placements.map(\.cell)).count, index + 2)
            XCTAssertEqual(next.addPoint, .zero)
            let newPlacement = next.placements.first { $0.room?.id == room.id }!
            XCTAssertEqual(newPlacement.cell.radiusSquared, 1)
            let byID = Dictionary(uniqueKeysWithValues: next.placements.map { ($0.id, $0) })
            var moves: [HoneycombCell: HoneycombCell] = [:]
            for old in previous.placements where old.room != nil {
                let moved = byID[old.id]!
                XCTAssertEqual(moved.room, old.room)
                if moved.cell != old.cell {
                    XCTAssertTrue(old.cell.neighbors.contains(moved.cell))
                    XCTAssertGreaterThanOrEqual(moved.cell.radiusSquared, old.cell.radiusSquared)
                    moves[old.cell] = moved.cell
                }
            }
            var chainLength = 0
            var cell = newPlacement.cell
            while let nextCell = moves[cell] {
                chainLength += 1
                cell = nextCell
                XCTAssertLessThanOrEqual(chainLength, moves.count)
            }
            XCTAssertEqual(chainLength, moves.count)
            XCTAssertEqual(next.placements.map { $0.cell.radiusSquared }.max(), HoneycombLayout.cells(count: index + 2).map(\.radiusSquared).max())
            if index > 12 { XCTAssertLessThan(moves.count, index / 2) }
            let duplicate = next.inserting(room)
            XCTAssertEqual(duplicate.placements.map(\.cell), next.placements.map(\.cell))
            previous = next
        }
    }

    func testFixturesAreStableAndAppearanceSurvivesReflow() {
        let rooms = Room.fixtures(count: 40)
        XCTAssertEqual(rooms, Room.fixtures(count: 40))
        let layout = HoneycombLayout(rooms: rooms)
        XCTAssertEqual(Set(layout.placements.compactMap { $0.room?.id }), Set(rooms.map(\.id)))
        for room in rooms { XCTAssertEqual(layout.placements.first { $0.room?.id == room.id }?.room, room) }
    }

    func testScaleBoundariesAndMonotonicFalloff() {
        let rect = CGRect(x: -200, y: -400, width: 400, height: 800)
        XCTAssertEqual(BubbleMetrics.scale(at: .zero, viewport: rect), 1)
        XCTAssertEqual(BubbleMetrics.scale(at: CGPoint(x: 70, y: 0), viewport: rect), 1, accuracy: 0.0001)
        XCTAssertEqual(BubbleMetrics.scale(at: CGPoint(x: 200, y: 0), viewport: rect), 0.5)
        XCTAssertEqual(BubbleMetrics.scale(at: CGPoint(x: 0, y: 400), viewport: rect), 0.5)
        XCTAssertEqual(BubbleMetrics.scale(at: CGPoint(x: 400, y: 800), viewport: rect), 0.5)
        XCTAssertEqual(BubbleMetrics.scale(at: .zero, viewport: .zero), 0.5)
        XCTAssertEqual(BubbleMetrics.opacity(at: .zero, viewport: rect), 1)
        XCTAssertEqual(BubbleMetrics.opacity(at: CGPoint(x: 70, y: 0), viewport: rect), 1, accuracy: 0.0001)
        for point in [CGPoint(x: 200, y: 0), CGPoint(x: 0, y: 400), CGPoint(x: 400, y: 800)] {
            XCTAssertEqual(BubbleMetrics.opacity(at: point, viewport: rect), 0.25)
        }
        XCTAssertEqual(BubbleMetrics.opacity(at: .zero, viewport: .zero), 0.25)
        XCTAssertEqual(BubbleMetrics.opacity(at: CGPoint(x: 135, y: 0), viewport: rect), 0.625, accuracy: 0.0001)
        XCTAssertEqual(BubbleMetrics.scale(at: CGPoint(x: 135, y: 0), viewport: rect), 0.75, accuracy: 0.0001)
        let opacities = (0...250).map { BubbleMetrics.opacity(at: CGPoint(x: $0, y: 0), viewport: rect) }
        XCTAssertEqual(opacities, opacities.sorted(by: >))
        let scales = (0...250).map { BubbleMetrics.scale(at: CGPoint(x: $0, y: 0), viewport: rect) }
        XCTAssertEqual(scales, scales.sorted(by: >))
    }

    func testCompressionPreservesCenterAndPullsEdgesInward() {
        let rect = CGRect(x: -200, y: -400, width: 400, height: 800)
        XCTAssertEqual(BubbleMetrics.displayPoint(.zero, viewport: rect), .zero)
        XCTAssertEqual(BubbleMetrics.displayPoint(CGPoint(x: 70, y: 0), viewport: rect), CGPoint(x: 70, y: 0))
        XCTAssertEqual(BubbleMetrics.displayPoint(CGPoint(x: 200, y: 0), viewport: rect), CGPoint(x: 172.375, y: 0))
        XCTAssertEqual(BubbleMetrics.displayPoint(CGPoint(x: 0, y: -400), viewport: rect), CGPoint(x: 0, y: -344.75))
        XCTAssertEqual(BubbleMetrics.displayPoint(CGPoint(x: 200, y: 0), viewport: .zero), CGPoint(x: 200, y: 0))
        let positions = (0...600).map { BubbleMetrics.displayPoint(CGPoint(x: $0, y: 0), viewport: rect).x }
        XCTAssertEqual(positions, positions.sorted())
        let inner = CGPoint(x: BubbleMetrics.pitch, y: 0)
        let outer = CGPoint(x: BubbleMetrics.pitch * 2, y: 0)
        let gap = BubbleMetrics.displayPoint(outer, viewport: rect).x - BubbleMetrics.displayPoint(inner, viewport: rect).x
        XCTAssertLessThan(gap, BubbleMetrics.pitch)
        XCTAssertGreaterThan(gap, BubbleMetrics.diameter / 2 * (BubbleMetrics.scale(at: inner, viewport: rect) + BubbleMetrics.scale(at: outer, viewport: rect)))
        // Translation of the viewport and world together must not change compression.
        let shifted = rect.offsetBy(dx: 500, dy: 300)
        let shiftedPoint = BubbleMetrics.displayPoint(CGPoint(x: 700, y: 300), viewport: shifted)
        XCTAssertEqual(shiftedPoint, CGPoint(x: 672.375, y: 300))
        // Local radial separation follows the scale, including beyond the edge.
        for x in stride(from: 80.0, through: 500.0, by: 20) {
            let before = BubbleMetrics.displayPoint(CGPoint(x: x - 0.01, y: 0), viewport: rect)
            let after = BubbleMetrics.displayPoint(CGPoint(x: x + 0.01, y: 0), viewport: rect)
            XCTAssertEqual((after.x - before.x) / 0.02,
                           1 - BubbleMetrics.compressionStrength * (1 - BubbleMetrics.scale(at: CGPoint(x: x, y: 0), viewport: rect)), accuracy: 0.001)
        }
    }

    func testStickyAddStaysInsideBoundaryAndUsesPinnedSize() {
        let viewport = CGRect(x: -200, y: -400, width: 400, height: 800)
        let center = BubbleMetrics.addPresentation(at: .zero, viewport: viewport)
        XCTAssertEqual(center.point, .zero)
        XCTAssertEqual(center.scale, 1)
        XCTAssertEqual(center.opacity, 1)
        let inset = BubbleMetrics.stickyAddDiameter / 2 + BubbleMetrics.stickyEdgeGap
        let boundary = viewport.insetBy(dx: inset, dy: inset)
        for point in [CGPoint(x: -2000, y: 0), CGPoint(x: 2000, y: 0),
                      CGPoint(x: 0, y: -2000), CGPoint(x: 0, y: 2000),
                      CGPoint(x: -2000, y: -2000), CGPoint(x: 2000, y: 2000)] {
            let result = BubbleMetrics.addPresentation(at: point, viewport: viewport)
            XCTAssertGreaterThanOrEqual(result.point.x, boundary.minX)
            XCTAssertLessThanOrEqual(result.point.x, boundary.maxX)
            XCTAssertGreaterThanOrEqual(result.point.y, boundary.minY)
            XCTAssertLessThanOrEqual(result.point.y, boundary.maxY)
            XCTAssertEqual(result.scale * BubbleMetrics.addDiameter, BubbleMetrics.stickyAddDiameter)
            XCTAssertEqual(result.opacity, 1)
            let shifted = BubbleMetrics.addPresentation(at: CGPoint(x: point.x + 700, y: point.y + 900),
                                                       viewport: viewport.offsetBy(dx: 700, dy: 900))
            XCTAssertEqual(shifted.point.x, result.point.x + 700, accuracy: 0.0001)
            XCTAssertEqual(shifted.point.y, result.point.y + 900, accuracy: 0.0001)
        }
        // Small scroll increments stay continuous through the blend and clamp.
        var previous = center
        for x in stride(from: 0.5, through: 600, by: 0.5) {
            let next = BubbleMetrics.addPresentation(at: CGPoint(x: x, y: 0), viewport: viewport)
            XCTAssertGreaterThanOrEqual(next.point.x, previous.point.x)
            XCTAssertLessThanOrEqual(next.point.x - previous.point.x, 0.501)
            XCTAssertLessThan(abs(next.scale - previous.scale), 0.02)
            XCTAssertLessThan(abs(next.opacity - previous.opacity), 0.02)
            previous = next
        }
        let tiny = BubbleMetrics.addPresentation(at: CGPoint(x: 100, y: 100),
                                                viewport: CGRect(x: 0, y: 0, width: 60, height: 60))
        XCTAssertEqual(tiny.point, CGPoint(x: 30, y: 30))
        let rooms = Room.fixtures(count: 10)
        let layout = HoneycombLayout(rooms: Array(rooms.dropLast())).inserting(rooms.last!)
        let distant = layout.visible(in: viewport.offsetBy(dx: 10000, dy: 10000))
        XCTAssertTrue(distant.contains { $0.room == nil })
        XCTAssertTrue(distant.contains { $0.room?.id == rooms.last!.id })
    }

    func testScrollBoundsFollowClusterAndBottomStickyClearance() {
        let size = CGSize(width: 400, height: 800)
        XCTAssertEqual(HoneycombLayout(rooms: []).cameraBounds(viewportSize: size), .zero)
        let layout = HoneycombLayout(rooms: Room.fixtures(count: 500))
        let bounds = layout.cameraBounds(viewportSize: size)
        let halfBubble = BubbleMetrics.stickyAddDiameter / 2
        for placement in layout.placements {
            let point = placement.point
            let center = CGPoint(x: min(bounds.maxX, max(bounds.minX, point.x)),
                                 y: min(bounds.maxY, max(bounds.minY, point.y)))
            let reachableViewport = CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2,
                                           width: size.width, height: size.height)
            XCTAssertEqual(BubbleMetrics.scale(at: point, viewport: reachableViewport), 1, accuracy: 0.0001)
        }
        let viewport = CGRect(origin: .zero, size: size)
        let bottom = BubbleMetrics.addPresentation(at: CGPoint(x: 200, y: 2000), viewport: viewport)
        XCTAssertEqual(bottom.point.y + halfBubble,
                       viewport.maxY - BubbleMetrics.stickyEdgeGap, accuracy: 0.001)
    }

    func testCullingRemainsBoundedForLargeCollections() {
        let viewport = CGRect(x: -200, y: -400, width: 400, height: 800)
        let medium = HoneycombLayout(rooms: Room.fixtures(count: 500))
        let large = HoneycombLayout(rooms: Room.fixtures(count: 5000))
        XCTAssertLessThan(medium.visible(in: viewport).count, 350)
        XCTAssertLessThan(large.visible(in: viewport).count, 400)
        let filled = HoneycombLayout(rooms: Room.fixtures(count: 1000))
        XCTAssertEqual(filled.visible(in: viewport).count, large.visible(in: viewport).count)
        let distant = CGRect(x: 1000, y: 500, width: 400, height: 800)
        XCTAssertFalse(large.visible(in: distant).isEmpty)
    }

    func testOpenRoomStaysRenderedOutsideViewport() {
        let layout = HoneycombLayout(rooms: Room.fixtures(count: 500))
        let viewport = CGRect(x: -200, y: -400, width: 400, height: 800)
        let far = layout.placements.max { hypot($0.point.x, $0.point.y) < hypot($1.point.x, $1.point.y) }!
        XCTAssertFalse(layout.visible(in: viewport).contains { $0.id == far.id })
        XCTAssertTrue(layout.visible(in: viewport, retainingRoomID: far.room!.id).contains { $0.id == far.id })
    }

    func testRemovalMovesOnlyOneInwardChain() {
        var layout = HoneycombLayout(rooms: [])
        for room in Room.fixtures(count: 60) { layout = layout.inserting(room) }
        for victim in Room.fixtures(count: 60).shuffled().prefix(30) {
            let before = Dictionary(uniqueKeysWithValues: layout.placements.map { ($0.id, $0.cell) })
            let removedCell = before[victim.id]!
            let after = layout.removing(victim.id)
            XCTAssertEqual(after.revision, layout.revision + 1)
            XCTAssertNil(after.insertedRoomID)
            XCTAssertFalse(after.placements.contains { $0.room?.id == victim.id })
            XCTAssertEqual(after.placements.count, layout.placements.count - 1)
            XCTAssertEqual(Set(after.placements.map(\.cell)).count, after.placements.count)
            XCTAssertEqual(after.placements.first { $0.room == nil }?.cell, HoneycombLayout.centerCell)
            // Moved rooms step one cell inward and form a chain starting at the removed slot.
            let moved = after.placements.filter { before[$0.id] != $0.cell }
            for placement in moved {
                let old = before[placement.id]!
                XCTAssertTrue(old.neighbors.contains(placement.cell))
                XCTAssertLessThanOrEqual(placement.cell.radiusSquared, old.radiusSquared)
            }
            if !moved.isEmpty { XCTAssertTrue(moved.contains { $0.cell == removedCell }) }
            layout = after
        }
    }

    func testInsertionAfterRemovalsStaysValid() {
        var layout = HoneycombLayout(rooms: Room.fixtures(count: 40))
        var present = Room.fixtures(count: 40)
        var generator = SystemRandomNumberGenerator()
        for step in 0..<300 {
            if !present.isEmpty, Bool.random(using: &generator) {
                let victim = present.remove(at: Int.random(in: 0..<present.count, using: &generator))
                layout = layout.removing(victim.id)
            } else {
                let room = Room(id: UUID(), createdAt: Date(timeIntervalSince1970: Double(1000 + step)),
                                name: "Room \(step)", emoji: "🍋", paletteIndex: 0)
                present.append(room)
                layout = layout.inserting(room)
            }
            XCTAssertEqual(Set(layout.placements.compactMap { $0.room?.id }), Set(present.map(\.id)))
            XCTAssertEqual(Set(layout.placements.map(\.cell)).count, layout.placements.count)
        }
    }

    func testRemovingUnknownRoomChangesNothing() {
        let layout = HoneycombLayout(rooms: Room.fixtures(count: 7))
        let same = layout.removing(UUID())
        XCTAssertEqual(same.revision, layout.revision)
        XCTAssertEqual(same.placements.map(\.cell), layout.placements.map(\.cell))
    }
}

final class RoomPaletteTests: XCTestCase {
    func testNewRoomsUseEveryPaletteColorAndNoOther() {
        let indices = Set((0..<400).map { _ in Room.random().paletteIndex })
        XCTAssertEqual(indices, Set(0..<Room.paletteCount))
        XCTAssertEqual(Set(Room.fixtures(count: 24).map(\.paletteIndex)), Set(0..<Room.paletteCount))
    }
}

final class HoneycombNearestCellTests: XCTestCase {
    func testNearestCellIsTheBubbleClosestToAPoint() {
        let layout = HoneycombLayout(rooms: Room.fixtures(count: 12))
        XCTAssertEqual(layout.nearestCell(to: .zero), HoneycombLayout.centerCell)
        for placement in layout.placements {
            let nudged = CGPoint(x: placement.point.x + 3, y: placement.point.y - 2)
            XCTAssertEqual(layout.nearestCell(to: nudged), placement.cell)
        }
        // With no rooms, Add alone is the nearest bubble everywhere.
        XCTAssertEqual(HoneycombLayout(rooms: []).nearestCell(to: CGPoint(x: 500, y: -300)), HoneycombLayout.centerCell)
    }
}
