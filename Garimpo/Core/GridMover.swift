import Foundation

/// Grid-aligned movement shared by the player, monsters and bags.
///
/// A mover is either resting exactly on the center of `cell`, or travelling from `cell`
/// towards the adjacent cell in `direction`, `progress` units along the way (0..<256).
/// It can never be between two cells diagonally, so turning only happens on cell centers.
struct GridMover: Equatable {
    private(set) var cell: GridPoint
    private(set) var direction: Direction?
    private(set) var progress: Int = 0

    init(cell: GridPoint) {
        self.cell = cell
    }

    var isMoving: Bool { direction != nil }

    var target: GridPoint? { direction.map { cell.moved($0) } }

    /// The cell whose center is closest to the mover (used for pickups and AI).
    var nearestCell: GridPoint {
        if let t = target, progress * 2 >= GridSpec.unitsPerCell { return t }
        return cell
    }

    /// Cells the mover currently overlaps.
    var occupiedCells: [GridPoint] {
        if let t = target { return [cell, t] }
        return [cell]
    }

    var unitX: Int { GridSpec.centerUnits(of: cell).x + (direction?.dx ?? 0) * progress }
    var unitY: Int { GridSpec.centerUnits(of: cell).y + (direction?.dy ?? 0) * progress }

    /// Starts a move from rest. Ignored while already moving.
    mutating func start(_ newDirection: Direction) {
        assert(direction == nil, "start(_:) called while moving")
        guard direction == nil else { return }
        direction = newDirection
        progress = 0
    }

    /// Turns around mid-way. The previous origin becomes the new target.
    mutating func reverse() {
        guard let d = direction else { return }
        if progress == 0 {
            direction = nil
            return
        }
        cell = cell.moved(d)
        direction = d.opposite
        progress = GridSpec.unitsPerCell - progress
    }

    /// Advances along the current move. When the target is reached the mover rests on it
    /// and the unused units are returned so the caller can chain the next move.
    mutating func advance(by units: Int) -> Int? {
        guard let d = direction else { return nil }
        progress += units
        if progress >= GridSpec.unitsPerCell {
            let leftover = progress - GridSpec.unitsPerCell
            cell = cell.moved(d)
            direction = nil
            progress = 0
            return leftover
        }
        return nil
    }

    mutating func place(at p: GridPoint) {
        cell = p
        direction = nil
        progress = 0
    }
}
