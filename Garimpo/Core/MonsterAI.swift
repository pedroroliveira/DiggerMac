import Foundation

/// Direction choices for monsters. Decisions are only taken on cell centers, so a monster can
/// never get caught on a corner: it either has a valid neighbouring cell or it waits.
///
/// - Chasing lurkers follow the shortest tunnel route to the player (breadth-first search).
/// - Chasing gnawers head straight for the player along the dominant axis, digging as they go.
/// - During the hunt everyone flees, maximising the distance to the player.
/// - With probability `1 - accuracy` a monster just wanders, which keeps them beatable.
enum MonsterAI {
    static let unreachable = Int.max

    struct Situation {
        var kind: MonsterKind
        var cell: GridPoint
        var lastDirection: Direction?
        /// Player cell, or nil when there is nobody to chase.
        var target: GridPoint?
        var fleeing: Bool
        var accuracy: Double
    }

    /// Breadth-first distance (in cells) from `origin` through open passages.
    static func distanceField(from origin: GridPoint,
                              terrain: TerrainGrid,
                              isBlocked: (GridPoint) -> Bool) -> [Int] {
        var dist = [Int](repeating: unreachable, count: GridSpec.cellCount)
        guard GridSpec.contains(origin) else { return dist }
        var queue = [origin]
        var head = 0
        dist[GridSpec.index(of: origin)] = 0
        while head < queue.count {
            let p = queue[head]
            head += 1
            let next = dist[GridSpec.index(of: p)] + 1
            for d in Direction.allCases where terrain.isOpen(from: p, d) {
                let q = p.moved(d)
                let qi = GridSpec.index(of: q)
                guard dist[qi] == unreachable, !isBlocked(q) else { continue }
                dist[qi] = next
                queue.append(q)
            }
        }
        return dist
    }

    static func options(kind: MonsterKind,
                        at cell: GridPoint,
                        terrain: TerrainGrid,
                        isBlocked: (GridPoint) -> Bool) -> [Direction] {
        Direction.allCases.filter { d in
            let q = cell.moved(d)
            guard GridSpec.contains(q), !isBlocked(q) else { return false }
            return kind == .gnawer || terrain.isOpen(from: cell, d)
        }
    }

    static func chooseDirection(_ s: Situation,
                                terrain: TerrainGrid,
                                distanceField: [Int]?,
                                isBlocked: (GridPoint) -> Bool,
                                rng: inout SplitMix64) -> Direction? {
        let all = options(kind: s.kind, at: s.cell, terrain: terrain, isBlocked: isBlocked)
        guard !all.isEmpty else { return nil }

        var forward = all
        if let last = s.lastDirection {
            forward = all.filter { $0 != last.opposite }
            if forward.isEmpty { forward = all }   // dead end: turn back
        }

        guard let target = s.target, rng.chance(s.accuracy) else {
            return forward.randomElement(using: &rng)
        }

        // Shuffle first so ties are broken without a directional bias.
        let shuffledForward = forward.shuffled(using: &rng)
        let shuffledAll = all.shuffled(using: &rng)

        if s.fleeing {
            func fleeScore(_ d: Direction) -> Int {
                let q = s.cell.moved(d)
                let manhattan = q.manhattan(to: target)
                if s.kind == .lurker, let field = distanceField {
                    let tunnel = field[GridSpec.index(of: q)]
                    return tunnel == unreachable ? 10_000 + manhattan : tunnel * 8 + manhattan
                }
                return manhattan
            }
            return shuffledForward.max { fleeScore($0) < fleeScore($1) }
        }

        switch s.kind {
        case .lurker:
            if let field = distanceField {
                let reachable = shuffledAll.filter { field[GridSpec.index(of: s.cell.moved($0))] != unreachable }
                if let best = reachable.min(by: {
                    field[GridSpec.index(of: s.cell.moved($0))] < field[GridSpec.index(of: s.cell.moved($1))]
                }) {
                    return best
                }
            }
            return greedy(shuffledForward, from: s.cell, to: target, terrain: terrain)
        case .gnawer:
            return greedy(shuffledForward, from: s.cell, to: target, terrain: terrain)
        }
    }

    /// Picks the step that reduces the Manhattan distance, preferring the axis with the larger
    /// gap and, among equals, cells that are already open.
    static func greedy(_ candidates: [Direction], from cell: GridPoint, to target: GridPoint,
                       terrain: TerrainGrid) -> Direction? {
        let dx = abs(target.col - cell.col)
        let dy = abs(target.row - cell.row)
        func score(_ d: Direction) -> Int {
            let q = cell.moved(d)
            var value = q.manhattan(to: target) * 4
            let dominantHorizontal = dx >= dy
            if d.isHorizontal != dominantHorizontal { value += 1 }
            if !terrain.isOpen(from: cell, d) { value += 2 }
            return value
        }
        return candidates.min { score($0) < score($1) }
    }
}
