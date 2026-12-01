import Foundation

/// Player movement: four directions, grid aligned, digging and pushing.
///
/// - While at rest on a cell center the most recently pressed direction that is possible wins.
/// - While moving, pressing the opposite direction turns around immediately; any other
///   direction is buffered and taken at the next cell center. This makes cornering forgiving
///   without ever allowing diagonal motion.
extension GameSimulation {
    enum PlayerMove: Equatable {
        case walk
        case dig
        case push(bagIndex: Int)
    }

    func playerMove(from cell: GridPoint, _ direction: Direction) -> PlayerMove? {
        let target = cell.moved(direction)
        guard GridSpec.contains(target) else { return nil }
        if let bagIndex = bagIndex(reserving: target) {
            guard direction.isHorizontal, canPushBag(at: bagIndex, direction) else { return nil }
            return .push(bagIndex: bagIndex)
        }
        return terrain.isOpen(from: cell, direction) ? .walk : .dig
    }

    func updatePlayer(_ input: TickInput) {
        guard player.isAlive, phase == .playing else { return }

        guard let current = player.mover.direction else {
            tryStartPlayerMove(input, budget: player.moveSpeed, fromRest: true)
            return
        }

        if input.directions.first == current.opposite {
            player.mover.reverse()
            player.facing = current.opposite
            player.moveSpeed = PlayerRules.walkSpeed   // the way back is already open
            player.isDigging = false
            player.pushingBagID = nil
        }

        if let leftover = player.mover.advance(by: player.moveSpeed) {
            player.isDigging = false
            player.pushingBagID = nil
            tryStartPlayerMove(input, budget: leftover, fromRest: false)
        }
    }

    private func tryStartPlayerMove(_ input: TickInput, budget: Int, fromRest: Bool) {
        guard let first = input.directions.first else { return }
        let cell = player.mover.cell
        for direction in input.directions {
            guard let move = playerMove(from: cell, direction) else { continue }
            startPlayerMove(direction, move)
            let units = fromRest ? player.moveSpeed : budget
            if units > 0 {
                _ = player.mover.advance(by: units)
                if case .push(let bagIndex) = move, bags.indices.contains(bagIndex) {
                    _ = bags[bagIndex].mover.advance(by: units)
                }
            }
            return
        }
        // Blocked everywhere: still turn to aim (useful for shooting).
        player.facing = first
    }

    private func startPlayerMove(_ direction: Direction, _ move: PlayerMove) {
        let from = player.mover.cell
        let target = from.moved(direction)
        player.facing = direction
        switch move {
        case .walk:
            player.moveSpeed = PlayerRules.walkSpeed
            player.isDigging = false
            player.pushingBagID = nil
        case .dig:
            player.moveSpeed = PlayerRules.digSpeed
            player.isDigging = true
            player.pushingBagID = nil
            emit(.playerDug(target))
        case .push(let bagIndex):
            player.moveSpeed = PlayerRules.pushSpeed
            player.isDigging = !terrain.isOpen(from: from, direction)
            startBagPush(at: bagIndex, direction)
            player.pushingBagID = bags[bagIndex].id
        }
        terrain.openPassage(from: from, direction)
        player.mover.start(direction)
    }
}
