import Foundation
import CoreGraphics

struct HoneycombCell: Hashable, Codable {
    let q: Int
    let r: Int

    private static let directions = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)]
    var neighbors: [HoneycombCell] {
        Self.directions.map { HoneycombCell(q: q + $0.0, r: r + $0.1) }
    }

    var radiusSquared: Int { q * q + q * r + r * r }
    /// How many steps away from the center cell (Add) this cell is: 1 for its neighbors.
    var ringFromCenter: Int { (abs(q) + abs(r) + abs(q + r)) / 2 }
    var point: CGPoint {
        CGPoint(x: CGFloat(q) * BubbleMetrics.pitch + CGFloat(r) * BubbleMetrics.pitch / 2,
                y: CGFloat(r) * BubbleMetrics.pitch * sqrt(3) / 2)
    }
}

struct RoomPlacement: Identifiable {
    let room: Room?
    let cell: HoneycombCell
    /// The room's id; nil for Add.
    var id: UUID? { room?.id }
    var point: CGPoint { cell.point }
}

/// Where every room sits, worked out again only when rooms are added, removed or edited, never
/// while scrolling. Positions use a stable world origin, with Add at the center.
struct HoneycombLayout {
    static let centerCell = HoneycombCell(q: 0, r: 0)
    let placements: [RoomPlacement]
    /// Where Add sits: the world origin.
    var addPoint: CGPoint { Self.centerCell.point }
    /// Moves on when rooms are added or removed: Home lays the field out again and springs the
    /// bubbles to their new places. It also turns the side a new room is added on.
    let revision: Int
    /// Moves on when a room's details change (its name, emoji or color), so Home redraws its
    /// bubble, without the layout spring or any change to where rooms go.
    let detailsVersion: Int
    let insertedRoomID: UUID?
    /// The room that last moved next to Add for new activity. The next move goes around it.
    let movedRoomID: UUID?
    /// Every room the latest layout change moved next to Add: one, or several when moves are
    /// applied together. They stay drawn and above their neighbors while they travel.
    let movedRoomIDs: Set<UUID>
    /// Added to the golden-angle turn that picks the side a new room goes to. Zero until a room
    /// moves next to Add; the turn then carries on from that room's new cell.
    private let turnOffset: Double
    private static let goldenAngle = 2.399963229728653

    /// Rooms go back to their saved cells. A saved cell is kept only if it is a room cell no
    /// further out than the number of rooms (where adding and removing can put one) and not
    /// already taken by a newer room. Every other room fills the nearest free cells, newest
    /// first, so with nothing saved the newest room sits next to Add.
    init(rooms: [Room], savedCells: [UUID: HoneycombCell] = [:]) {
        insertedRoomID = nil
        movedRoomID = nil
        movedRoomIDs = []
        turnOffset = 0
        revision = rooms.count
        let addCell = Self.centerCell
        let sorted = rooms.sorted {
            if $0.createdAt == $1.createdAt { return $0.id.uuidString > $1.id.uuidString }
            return $0.createdAt > $1.createdAt
        }
        var result = [RoomPlacement(room: nil, cell: addCell)]
        var taken: Set<HoneycombCell> = [addCell]
        var unplaced: [Room] = []
        for room in sorted {
            if let cell = savedCells[room.id], (1...max(1, rooms.count)).contains(cell.ringFromCenter),
               taken.insert(cell).inserted {
                result.append(RoomPlacement(room: room, cell: cell))
            } else {
                unplaced.append(room)
            }
        }
        let free = Self.cells(count: rooms.count + 1).filter { !taken.contains($0) }
        for (room, cell) in zip(unplaced, free) {
            result.append(RoomPlacement(room: room, cell: cell))
        }
        placements = result
        detailsVersion = 0
    }

    /// Each room's cell, as saved with the room.
    var roomCells: [UUID: HoneycombCell] {
        Dictionary(placements.compactMap { placement in placement.room.map { ($0.id, placement.cell) } },
                   uniquingKeysWith: { first, _ in first })
    }

    private init(placements: [RoomPlacement], revision: Int, detailsVersion: Int, insertedRoomID: UUID?,
                 movedRoomID: UUID? = nil, movedRoomIDs: Set<UUID> = [], turnOffset: Double) {
        self.placements = placements
        self.revision = revision
        self.detailsVersion = detailsVersion
        self.insertedRoomID = insertedRoomID
        self.movedRoomID = movedRoomID
        self.movedRoomIDs = movedRoomIDs
        self.turnOffset = turnOffset
    }

    /// The same layout with a room's details changed (its name, emoji or color), in the same place.
    /// Only the details version moves on: nothing springs, the newest room stays the newest, and
    /// where the next room goes is unchanged.
    func replacing(_ room: Room) -> HoneycombLayout {
        guard placements.contains(where: { $0.room?.id == room.id }) else { return self }
        let changed = placements.map { $0.room?.id == room.id ? RoomPlacement(room: room, cell: $0.cell) : $0 }
        return HoneycombLayout(placements: changed, revision: revision, detailsVersion: detailsVersion + 1,
                               insertedRoomID: insertedRoomID, movedRoomID: movedRoomID, movedRoomIDs: movedRoomIDs,
                               turnOffset: turnOffset)
    }

    /// The bubble (a room or Add) whose center is nearest a point of the field. Every layout holds
    /// Add, so there is always one.
    func nearestCell(to point: CGPoint) -> HoneycombCell {
        placements.min { lhs, rhs in
            let a = lhs.point, b = rhs.point
            return (a.x - point.x) * (a.x - point.x) + (a.y - point.y) * (a.y - point.y)
                < (b.x - point.x) * (b.x - point.x) + (b.y - point.y) * (b.y - point.y)
        }?.cell ?? Self.centerCell
    }

    /// Preserve every slot except one adjacent chain connecting Add to the frontier.
    func inserting(_ room: Room) -> HoneycombLayout {
        // Rotate the preferred direction so pushes do not repeatedly sweep the same side; ties
        // remain deterministic for previews.
        inserting(room, toward: Double(revision) * Self.goldenAngle + turnOffset)
    }

    /// The room takes the cell next to Add at the start of one outward chain, and every room on the
    /// chain moves one cell out. The chain ends in an open cell nearest the center, or in `gap`:
    /// whichever lies furthest toward `angle`. It goes around the room in `kept` when it can still
    /// start within 60° of `angle`, so that room stays next to Add.
    private func inserting(_ room: Room, toward angle: Double, orInto gap: HoneycombCell? = nil,
                           keeping kept: HoneycombCell? = nil) -> HoneycombLayout {
        guard !placements.contains(where: { $0.room?.id == room.id }) else { return self }
        let occupied = Set(placements.map(\.cell))
        let frontier = Set(occupied.flatMap(\.neighbors)).subtracting(occupied)
        let (cosine, sine) = (cos(angle), sin(angle))
        func along(_ cell: HoneycombCell) -> Double { Double(cell.point.x) * cosine + Double(cell.point.y) * sine }
        // Fill the closest open shell first.
        let nearest = frontier.min { $0.radiusSquared < $1.radiusSquared }!.radiusSquared
        var targets: [HoneycombCell] = frontier.filter { $0.radiusSquared == nearest }
        if let gap, gap.radiusSquared != nearest, frontier.contains(gap) { targets.append(gap) }
        targets.sort {
            let a = along($0), b = along($1)
            if a != b { return a > b }
            if $0.r != $1.r { return $0.r < $1.r }
            return $0.q < $1.q
        }
        func firstChain(through cells: Set<HoneycombCell>) -> [HoneycombCell]? {
            for target in targets {
                if let chain = Self.outwardChain(to: target, through: cells) { return chain }
            }
            return nil
        }
        // A nearest open cell always has a chain: every cell closer to the center is occupied, and
        // every cell has a neighbor closer to the center. Only a gap further out may have none.
        guard var chain = firstChain(through: occupied) else {
            preconditionFailure("Missing insertion path through compact honeycomb")
        }
        // Going around `kept` starts from another cell next to Add within 60° of the angle: at least
        // half a pitch along it, give or take rounding.
        if let kept, chain[0] == kept {
            let closed = Self.centerCell.neighbors.filter {
                $0 == kept || along($0) < Double(BubbleMetrics.pitch) / 2 - 0.001
            }
            if let around = firstChain(through: occupied.subtracting(closed)) { chain = around }
        }
        let moves = Dictionary(uniqueKeysWithValues: zip(chain.dropLast(), chain.dropFirst()))
        let shifted = placements.map { placement in
            RoomPlacement(room: placement.room, cell: moves[placement.cell] ?? placement.cell)
        }
        return HoneycombLayout(placements: shifted + [RoomPlacement(room: room, cell: chain[0])],
                               revision: revision + 1, detailsVersion: detailsVersion, insertedRoomID: room.id,
                               turnOffset: turnOffset)
    }

    /// A shortest chain of occupied cells from the cell next to Add out to `target`, never stepping
    /// closer to the center; nil when there is none.
    private static func outwardChain(to target: HoneycombCell, through occupied: Set<HoneycombCell>) -> [HoneycombCell]? {
        // Breadth-first search finds a shortest chain of occupied neighbors. Restrict
        // it to outward steps, avoiding cycles and pulling old rooms inward.
        var queue = [centerCell]
        var visited: Set<HoneycombCell> = [centerCell]
        var parent: [HoneycombCell: HoneycombCell] = [:]
        var cursor = 0
        while cursor < queue.count && !visited.contains(target) {
            let cell = queue[cursor]
            cursor += 1
            let neighbors = cell.neighbors.sorted {
                let a = HoneycombCell(q: $0.q - target.q, r: $0.r - target.r).radiusSquared
                let b = HoneycombCell(q: $1.q - target.q, r: $1.r - target.r).radiusSquared
                if a != b { return a < b }
                if $0.r != $1.r { return $0.r < $1.r }
                return $0.q < $1.q
            }
            for next in neighbors where next.radiusSquared >= cell.radiusSquared
                && (occupied.contains(next) || next == target) && !visited.contains(next) {
                visited.insert(next)
                parent[next] = cell
                queue.append(next)
            }
        }
        guard parent[target] != nil else { return nil }
        var chain = [target]
        while let inward = parent[chain[chain.count - 1]], inward != centerCell { chain.append(inward) }
        return Array(chain.reversed())
    }

    /// A room with new activity moves next to Add: it leaves its cell as if removed (one chain
    /// slides inward into the gap), then comes back as if added (one chain slides outward), on its
    /// own side of Add. A room already next to Add stays, and so does everything else. Nothing
    /// counts as newly added.
    func movingToCenter(_ id: UUID) -> HoneycombLayout {
        guard let placement = placements.first(where: { $0.room?.id == id }), let room = placement.room,
              placement.cell.ringFromCenter > 1 else { return self }
        let removed = removing(id)
        // The outward chain may also end in the cell the inward one emptied, and leans toward where
        // the room was, so the room lands on its own side and doesn't cross Add.
        let remaining = Set(removed.placements.map(\.cell))
        let gap = placements.first { !remaining.contains($0.cell) }?.cell
        // The room placed next to Add just before, moved or added, stays there if another cell will do.
        let kept = (movedRoomID ?? insertedRoomID).flatMap { keptID in placements.first { $0.room?.id == keptID }?.cell }
        let moved = removed.inserting(room, toward: atan2(Double(placement.point.y), Double(placement.point.x)),
                                      orInto: gap, keeping: kept)
        // The next new room turns on by the golden angle from here, so it doesn't push this one out.
        // Inserting puts the room last.
        let landing = moved.placements[moved.placements.count - 1].point
        let turn = atan2(Double(landing.y), Double(landing.x)) - Double(revision) * Self.goldenAngle
        return HoneycombLayout(placements: moved.placements, revision: revision + 1, detailsVersion: detailsVersion,
                               insertedRoomID: insertedRoomID == id ? nil : insertedRoomID, movedRoomID: id,
                               movedRoomIDs: [id], turnOffset: turn)
    }

    /// Several rooms move next to Add in one layout change, in order. Every room that moved stays
    /// drawn while it travels, not just the last.
    func movingToCenter(_ ids: [UUID]) -> HoneycombLayout {
        var next = self
        var moved: Set<UUID> = []
        for id in ids {
            let step = next.movingToCenter(id)
            if step.revision != next.revision { moved.insert(id) }
            next = step
        }
        guard !moved.isEmpty else { return self }
        return HoneycombLayout(placements: next.placements, revision: next.revision, detailsVersion: next.detailsVersion,
                               insertedRoomID: next.insertedRoomID, movedRoomID: next.movedRoomID,
                               movedRoomIDs: moved, turnOffset: next.turnOffset)
    }

    /// The inverse of insertion: one chain of neighbors slides inward to fill the gap, ending at
    /// the outermost room reachable by outward steps. Every other room keeps its slot.
    func removing(_ id: UUID) -> HoneycombLayout {
        guard let removed = placements.first(where: { $0.room?.id == id })?.cell else { return self }
        let roomCells = Set(placements.compactMap { $0.room == nil ? nil : $0.cell })
        // Breadth-first search keeps the chain as short as possible for the chosen end.
        var queue = [removed]
        var visited: Set<HoneycombCell> = [removed]
        var parent: [HoneycombCell: HoneycombCell] = [:]
        var end = removed
        var cursor = 0
        while cursor < queue.count {
            let cell = queue[cursor]
            cursor += 1
            if cell.radiusSquared > end.radiusSquared { end = cell }
            let neighbors = cell.neighbors.sorted {
                if $0.r != $1.r { return $0.r < $1.r }
                return $0.q < $1.q
            }
            for next in neighbors where next.radiusSquared >= cell.radiusSquared
                && roomCells.contains(next) && !visited.contains(next) {
                visited.insert(next)
                parent[next] = cell
                queue.append(next)
            }
        }
        // Each room on the chain moves one step inward, into its parent's slot.
        var moves: [HoneycombCell: HoneycombCell] = [:]
        var cell = end
        while let inward = parent[cell] {
            moves[cell] = inward
            cell = inward
        }
        let remaining = placements.filter { $0.room?.id != id }.map { placement in
            RoomPlacement(room: placement.room, cell: moves[placement.cell] ?? placement.cell)
        }
        return HoneycombLayout(placements: remaining, revision: revision + 1, detailsVersion: detailsVersion,
                               insertedRoomID: nil, turnOffset: turnOffset)
    }

    static func cells(count: Int) -> [HoneycombCell] {
        // A square in axial coordinates contains the complete Euclidean disk selected below.
        let extent = max(2, Int(ceil(sqrt(Double(max(1, count))))) + 2)
        return (-extent...extent).flatMap { q in
            (-extent...extent).map { HoneycombCell(q: q, r: $0) }
        }.sorted {
            if $0.radiusSquared != $1.radiusSquared { return $0.radiusSquared < $1.radiusSquared }
            if $0.r != $1.r { return $0.r < $1.r }
            return $0.q < $1.q
        }.prefix(count).map { $0 }
    }

    /// Camera centers that let every outer bubble reach the full-size inner ellipse.
    /// Small clusters stay centered and rely on native bounce instead of blank scroll space.
    func cameraBounds(viewportSize: CGSize) -> CGRect {
        // Inscribe a rectangle in the full-size ellipse so diagonal extremes qualify too.
        let reachX = max(0, viewportSize.width / 2 * BubbleMetrics.fullScaleRadius / sqrt(2) - BubbleMetrics.scrollEdgeAllowance)
        let reachY = max(0, viewportSize.height / 2 * BubbleMetrics.fullScaleRadius / sqrt(2) - BubbleMetrics.scrollEdgeAllowance)
        let points = placements.map(\.point)
        // Include the newest room's exact center, even for a small cluster.
        let focus = placements.first { $0.room?.id == insertedRoomID && $0.room != nil }?.point ?? .zero
        let minX = min(0, focus.x, (points.map(\.x).min() ?? 0) + reachX)
        let maxX = max(0, focus.x, (points.map(\.x).max() ?? 0) - reachX)
        let minY = min(0, focus.y, (points.map(\.y).min() ?? 0) + reachY)
        let maxY = max(0, focus.y, (points.map(\.y).max() ?? 0) - reachY)
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }

    /// `retainingRoomID` keeps an open room's bubble rendered so its zoom transition can return to it.
    func visible(in viewport: CGRect, retainingRoomID: UUID? = nil) -> [RoomPlacement] {
        let buffered = viewport.insetBy(dx: -BubbleMetrics.renderMargin, dy: -BubbleMetrics.renderMargin)
        return placements.filter {
            guard let id = $0.room?.id else { return true }
            return id == insertedRoomID || movedRoomIDs.contains(id) || id == retainingRoomID
                || buffered.contains(BubbleMetrics.displayPoint($0.point, viewport: viewport))
        }
    }
}
