import Foundation
import CoreGraphics

struct HoneycombCell: Hashable, Codable {
    let q: Int
    let r: Int

    static let directions = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)]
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
    var id: String { room?.id.uuidString ?? "add-room" }
    var point: CGPoint { cell.point }
}

/// Where every room sits, worked out again only when rooms are added, removed or edited, never
/// while scrolling. Positions use a stable world origin, with Add at the center.
struct HoneycombLayout {
    static let centerCell = HoneycombCell(q: 0, r: 0)
    let placements: [RoomPlacement]
    let addPoint: CGPoint
    /// Moves on when rooms are added or removed: Home lays the field out again and springs the
    /// bubbles to their new places. It also turns the side a new room is added on.
    let revision: Int
    /// Moves on when a room's details change (its name, emoji or color), so Home redraws its
    /// bubble, without the layout spring or any change to where rooms go.
    let detailsVersion: Int
    let insertedRoomID: UUID?
    /// The room that last moved next to Add for new activity. It stays drawn and above its
    /// neighbors while it travels.
    let movedRoomID: UUID?

    /// Rooms go back to their saved cells. A saved cell is kept only if it is a room cell no
    /// further out than the number of rooms (where adding and removing can put one) and not
    /// already taken by a newer room. Every other room fills the nearest free cells, newest
    /// first, so with nothing saved the newest room sits next to Add.
    init(rooms: [Room], savedCells: [UUID: HoneycombCell] = [:], insertedRoomID: UUID? = nil) {
        self.insertedRoomID = insertedRoomID
        movedRoomID = nil
        revision = rooms.count
        let addCell = Self.centerCell
        addPoint = addCell.point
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
                 movedRoomID: UUID? = nil) {
        self.placements = placements
        self.revision = revision
        self.detailsVersion = detailsVersion
        self.insertedRoomID = insertedRoomID
        self.movedRoomID = movedRoomID
        addPoint = Self.centerCell.point
    }

    /// The same layout with a room's details changed (its name, emoji or color), in the same place.
    /// Only the details version moves on: nothing springs, the newest room stays the newest, and
    /// where the next room goes is unchanged.
    func replacing(_ room: Room) -> HoneycombLayout {
        guard placements.contains(where: { $0.room?.id == room.id }) else { return self }
        let changed = placements.map { $0.room?.id == room.id ? RoomPlacement(room: room, cell: $0.cell) : $0 }
        return HoneycombLayout(placements: changed, revision: revision, detailsVersion: detailsVersion + 1,
                               insertedRoomID: insertedRoomID, movedRoomID: movedRoomID)
    }

    /// The bubble (a room or Add) whose center is nearest a point of the field; nil when empty.
    func nearestCell(to point: CGPoint) -> HoneycombCell? {
        placements.min { lhs, rhs in
            let a = lhs.point, b = rhs.point
            return (a.x - point.x) * (a.x - point.x) + (a.y - point.y) * (a.y - point.y)
                < (b.x - point.x) * (b.x - point.x) + (b.y - point.y) * (b.y - point.y)
        }?.cell
    }

    /// Preserve every slot except one adjacent chain connecting Add to the frontier.
    func inserting(_ room: Room) -> HoneycombLayout {
        guard !placements.contains(where: { $0.room?.id == room.id }) else { return self }
        let occupied = Set(placements.map(\.cell))
        let frontier = Set(occupied.flatMap(\.neighbors)).subtracting(occupied)
        // Fill the closest open shell first. Rotate the preferred direction so pushes
        // do not repeatedly sweep the same side; ties remain deterministic for previews.
        let angle = Double(revision) * 2.399963229728653
        let target = frontier.sorted {
            if $0.radiusSquared != $1.radiusSquared { return $0.radiusSquared < $1.radiusSquared }
            let a = Double($0.point.x) * cos(angle) + Double($0.point.y) * sin(angle)
            let b = Double($1.point.x) * cos(angle) + Double($1.point.y) * sin(angle)
            if a != b { return a > b }
            if $0.r != $1.r { return $0.r < $1.r }
            return $0.q < $1.q
        }.first!
        // Breadth-first search finds a shortest chain of occupied neighbors. Restrict
        // it to outward steps, avoiding cycles and pulling old rooms inward.
        var queue = [Self.centerCell]
        var visited: Set<HoneycombCell> = [Self.centerCell]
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
        // The target is a nearest open cell, so every cell closer to the center is occupied, and
        // every cell has a neighbor closer to the center: an outward chain to it always exists, even
        // after removals have left holes further out.
        precondition(parent[target] != nil, "Missing insertion path through compact honeycomb")
        var moves: [HoneycombCell: HoneycombCell] = [:]
        var destination = target
        while let source = parent[destination], source != Self.centerCell {
            moves[source] = destination
            destination = source
        }
        let shifted = placements.map { placement in
            RoomPlacement(room: placement.room, cell: moves[placement.cell] ?? placement.cell)
        }
        return HoneycombLayout(placements: shifted + [RoomPlacement(room: room, cell: destination)],
                               revision: revision + 1, detailsVersion: detailsVersion, insertedRoomID: room.id)
    }

    /// A room with new activity moves next to Add: it leaves its cell as if removed (one chain
    /// slides inward into the gap), then comes back as if added (one chain slides outward). A room
    /// already next to Add stays, and so does everything else. Nothing counts as newly added.
    func movingToCenter(_ id: UUID) -> HoneycombLayout {
        guard let placement = placements.first(where: { $0.room?.id == id }), let room = placement.room,
              placement.cell.ringFromCenter > 1 else { return self }
        let moved = removing(id).inserting(room)
        return HoneycombLayout(placements: moved.placements, revision: revision + 1, detailsVersion: detailsVersion,
                               insertedRoomID: insertedRoomID == id ? nil : insertedRoomID, movedRoomID: id)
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
                               insertedRoomID: nil)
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
            $0.room == nil || $0.room?.id == insertedRoomID || $0.room?.id == movedRoomID || $0.room?.id == retainingRoomID
                || buffered.contains(BubbleMetrics.displayPoint($0.point, viewport: viewport))
        }
    }
}
