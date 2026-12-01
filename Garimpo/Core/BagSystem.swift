import Foundation

/// Gold bags: resting → (pushed) → wobbling → falling → resting or burst into gold.
///
/// Rules that keep the outcome deterministic:
/// - Bags are processed bottom-up (then left to right, then by id) every tick.
/// - A bag reserves both its current cell and the cell it is moving into; nothing else may
///   enter those cells, so two bags can never overlap.
/// - A falling bag waits (still falling) if the cell below is reserved by another falling bag.
/// - Monsters are marked as dying the moment they are crushed, so they cannot be crushed or
///   score twice; the player can only die once per life (see `killPlayer`).
extension GameSimulation {
    func bagIndex(reserving cell: GridPoint, excluding id: Int? = nil) -> Int? {
        bags.firstIndex { $0.id != id && ($0.mover.cell == cell || $0.mover.target == cell) }
    }

    func canPushBag(at index: Int, _ direction: Direction) -> Bool {
        guard direction.isHorizontal, bags.indices.contains(index) else { return false }
        let bag = bags[index]
        guard bag.state == .resting, !bag.mover.isMoving else { return false }
        let destination = bag.mover.cell.moved(direction)
        guard GridSpec.contains(destination),
              bagIndex(reserving: destination) == nil,
              !emeralds.contains(destination),
              goldIndex(at: destination) == nil else { return false }
        if monsters.contains(where: { $0.isAlive && $0.mover.occupiedCells.contains(destination) }) {
            return false
        }
        return true
    }

    func startBagPush(at index: Int, _ direction: Direction) {
        let from = bags[index].mover.cell
        terrain.openPassage(from: from, direction)
        bags[index].mover.start(direction)
        bags[index].state = .pushed
        bags[index].speed = PlayerRules.pushSpeed
        emit(.bagPushed(bagID: bags[index].id))
    }

    /// A bag is supported by dirt, by the bottom of the mine, or by another bag that is not falling.
    func isBagSupported(at index: Int) -> Bool {
        let bag = bags[index]
        let below = bag.mover.cell.moved(.down)
        guard GridSpec.contains(below) else { return true }
        if !terrain.isDug(below) { return true }
        return bags.contains { other in
            other.id != bag.id && !other.isFalling && (other.mover.cell == below || other.mover.target == below)
        }
    }

    func updateBags() {
        guard !bags.isEmpty else { return }
        let order = bags.sorted { a, b in
            if a.mover.cell.row != b.mover.cell.row { return a.mover.cell.row > b.mover.cell.row }
            if a.mover.cell.col != b.mover.cell.col { return a.mover.cell.col < b.mover.cell.col }
            return a.id < b.id
        }.map(\.id)
        for id in order {
            updateBag(id: id)
        }
    }

    private func updateBag(id: Int) {
        guard let i = bags.firstIndex(where: { $0.id == id }) else { return }
        switch bags[i].state {
        case .resting:
            if !isBagSupported(at: i) {
                bags[i].state = .wobbling(ticksLeft: BagRules.wobbleTicks)
                emit(.bagWobbling(bagID: id))
            }
        case .wobbling(let left):
            if isBagSupported(at: i) {
                bags[i].state = .resting
            } else if left <= 1 {
                bags[i].state = .falling(cellsFallen: 0)
                bags[i].speed = BagRules.fallSpeed
                emit(.bagFalling(bagID: id))
                continueFall(bagID: id, budget: BagRules.fallSpeed)
            } else {
                bags[i].state = .wobbling(ticksLeft: left - 1)
            }
        case .pushed:
            if bags[i].mover.advance(by: bags[i].speed) != nil {
                bags[i].state = .resting
                if !isBagSupported(at: i) {
                    bags[i].state = .wobbling(ticksLeft: BagRules.wobbleTicks)
                    emit(.bagWobbling(bagID: id))
                }
            }
        case .falling:
            continueFall(bagID: id, budget: BagRules.fallSpeed)
        }
    }

    private func continueFall(bagID: Int, budget: Int) {
        guard let i = bags.firstIndex(where: { $0.id == bagID }) else { return }
        var remaining = budget
        if bags[i].mover.isMoving {
            guard let leftover = bags[i].mover.advance(by: remaining) else {
                crushEntities(underBagAt: i)
                return
            }
            if case .falling(let n) = bags[i].state {
                bags[i].state = .falling(cellsFallen: n + 1)
            }
            remaining = leftover
        }

        // Resting on a cell center: keep falling, wait, or land.
        let cell = bags[i].mover.cell
        let below = cell.moved(.down)
        guard GridSpec.contains(below) else {
            land(bagAt: i)
            return
        }
        if !terrain.isDug(below) {
            land(bagAt: i)
            return
        }
        if let other = bagIndex(reserving: below, excluding: bagID) {
            if bags[other].isFalling {
                return   // wait for the bag underneath to move on
            }
            land(bagAt: i)
            return
        }

        terrain.openPassage(from: cell, .down)
        if emeralds.remove(below) != nil {
            emit(.emeraldDestroyed(below))
        }
        if let g = goldIndex(at: below) {
            goldPiles.remove(at: g)
        }
        bags[i].mover.start(.down)
        if remaining > 0 {
            _ = bags[i].mover.advance(by: remaining)
        }
        crushEntities(underBagAt: i)
    }

    private func land(bagAt index: Int) {
        guard case .falling(let fallen) = bags[index].state else { return }
        let id = bags[index].id
        let cell = bags[index].mover.cell
        if fallen >= BagRules.breakDistanceCells {
            bags.remove(at: index)
            addGold(at: cell)
            emit(.bagBroke(bagID: id, at: cell))
        } else {
            bags[index].state = .resting
            bags[index].speed = 0
            emit(.bagLanded(bagID: id))
        }
    }

    /// Kills whatever is directly under a falling bag. The hunt does not protect the player.
    private func crushEntities(underBagAt index: Int) {
        let bx = bags[index].mover.unitX
        let by = bags[index].mover.unitY
        let horizontal = BagRules.crushHorizontalPixels * GridSpec.unitsPerPixel
        let vertical = BagRules.crushVerticalPixels * GridSpec.unitsPerPixel
        func isUnder(_ x: Int, _ y: Int) -> Bool {
            abs(x - bx) < horizontal && y - by >= 0 && y - by < vertical
        }
        if player.isAlive, isUnder(player.mover.unitX, player.mover.unitY) {
            killPlayer()
        }
        for m in monsters.indices where monsters[m].isAlive {
            if isUnder(monsters[m].mover.unitX, monsters[m].mover.unitY) {
                killMonster(at: m, cause: .bag)
            }
        }
    }

    /// Runs the bag rules until nothing moves (used before a respawn).
    func stabilizeBags() {
        var guardTicks = BagRules.stabilizeMaxTicks
        while guardTicks > 0, bags.contains(where: { $0.state != .resting }) {
            updateBags()
            guardTicks -= 1
        }
    }
}
