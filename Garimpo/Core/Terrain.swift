import Foundation

/// Source of truth for the mine's terrain.
///
/// A cell is either dirt or dug (tunnel). Passages between two neighbouring cells are tracked
/// separately: two parallel tunnels in adjacent rows are *not* connected unless something dug
/// through the thin wall between them. Walkers (the tunnel-bound monsters, the projectile) may
/// only cross open passages; diggers open passages as they move.
struct TerrainGrid: Equatable {
    /// `true` when the cell has been dug.
    private(set) var dug: [Bool]
    /// Passage between (c, r) and (c + 1, r), indexed by the left cell.
    private(set) var openRight: [Bool]
    /// Passage between (c, r) and (c, r + 1), indexed by the upper cell.
    private(set) var openDown: [Bool]

    init() {
        dug = Array(repeating: false, count: GridSpec.cellCount)
        openRight = dug
        openDown = dug
    }

    func isDug(_ p: GridPoint) -> Bool {
        GridSpec.contains(p) && dug[GridSpec.index(of: p)]
    }

    /// Whether the passage from `p` towards `direction` is open (both cells are then dug).
    func isOpen(from p: GridPoint, _ direction: Direction) -> Bool {
        let q = p.moved(direction)
        guard GridSpec.contains(p), GridSpec.contains(q) else { return false }
        switch direction {
        case .right: return openRight[GridSpec.index(of: p)]
        case .left: return openRight[GridSpec.index(of: q)]
        case .down: return openDown[GridSpec.index(of: p)]
        case .up: return openDown[GridSpec.index(of: q)]
        }
    }

    func openDirections(from p: GridPoint) -> [Direction] {
        Direction.allCases.filter { isOpen(from: p, $0) }
    }

    mutating func dig(_ p: GridPoint) {
        guard GridSpec.contains(p) else { return }
        dug[GridSpec.index(of: p)] = true
    }

    /// Digs both cells and opens the passage between them.
    mutating func openPassage(from p: GridPoint, _ direction: Direction) {
        let q = p.moved(direction)
        guard GridSpec.contains(p), GridSpec.contains(q) else { return }
        dig(p)
        dig(q)
        switch direction {
        case .right: openRight[GridSpec.index(of: p)] = true
        case .left: openRight[GridSpec.index(of: q)] = true
        case .down: openDown[GridSpec.index(of: p)] = true
        case .up: openDown[GridSpec.index(of: q)] = true
        }
    }

    var dugCellCount: Int { dug.reduce(0) { $0 + ($1 ? 1 : 0) } }
}
