import Foundation

/// Monster entry, movement and transformation.
extension GameSimulation {
    func updateMonsters() {
        updateSpawning()
        for id in monsters.map(\.id) {
            updateMonster(id: id)
        }
        monsters.removeAll {
            if case .dying(let left, _) = $0.state { return left <= 0 }
            return false
        }
    }

    // MARK: Entry

    func updateSpawning() {
        if spawnCooldown > 0 {
            spawnCooldown -= 1
            return
        }
        guard spawnedMonsters < settings.totalMonsters,
              aliveMonsterCount < settings.maxConcurrentMonsters else { return }
        let points = map.spawnPoints
        for k in 0..<points.count {
            let index = (nextSpawnPointIndex + k) % points.count
            let p = points[index]
            guard isSpawnPointFree(p) else { continue }
            spawnMonster(at: p, kind: .lurker)
            nextSpawnPointIndex = (index + 1) % points.count
            spawnCooldown = settings.spawnIntervalTicks
            return
        }
        // Every entry is blocked (player nearby, bag or monster on it): retry next tick.
    }

    func isSpawnPointFree(_ p: GridPoint) -> Bool {
        if bagIndex(reserving: p) != nil { return false }
        if monsters.contains(where: { $0.isAlive && $0.mover.occupiedCells.contains(p) }) { return false }
        if player.isAlive {
            for c in player.mover.occupiedCells where c.manhattan(to: p) < MonsterRules.minSpawnDistanceToPlayer {
                return false
            }
        }
        return true
    }

    @discardableResult
    func spawnMonster(at p: GridPoint, kind: MonsterKind) -> Int {
        let id = makeID()
        var monster = Monster(id: id, kind: kind, state: .emerging(ticksLeft: MonsterRules.emergeTicks),
                              mover: GridMover(cell: p))
        if kind == .gnawer { monster.gnawerTicksLeft = settings.gnawerDurationTicks }
        monsters.append(monster)
        spawnedMonsters += 1
        terrain.dig(p)
        emit(.monsterEmerging(id: id, at: p))
        return id
    }

    // MARK: Update

    private func updateMonster(id: Int) {
        guard let i = monsters.firstIndex(where: { $0.id == id }) else { return }
        switch monsters[i].state {
        case .emerging(let left):
            monsters[i].state = left <= 1 ? .active : .emerging(ticksLeft: left - 1)
        case .transforming(let left, let kind):
            if left <= 1 {
                monsters[i].kind = kind
                monsters[i].state = .active
                monsters[i].gnawerTicksLeft = kind == .gnawer ? settings.gnawerDurationTicks : 0
                monsters[i].stuckTicks = 0
                monsters[i].wantsTransform = false
            } else {
                monsters[i].state = .transforming(ticksLeft: left - 1, into: kind)
            }
        case .dying(let left, let cause):
            monsters[i].state = .dying(ticksLeft: left - 1, cause: cause)
        case .active:
            moveMonster(at: i)
        }
    }

    func monsterSpeed(_ monster: Monster) -> Int {
        var speed = monster.kind == .lurker ? settings.lurkerSpeed : settings.gnawerSpeed
        if hunt != nil {
            speed = speed * settings.fleeSpeedPercent / 100
        }
        return max(MonsterRules.minimumSpeed, speed)
    }

    private func moveMonster(at i: Int) {
        if hunt == nil {
            switch monsters[i].kind {
            case .lurker:
                if !monsters[i].wantsTransform,
                   rng.chance(settings.transformChancePerSecond / Double(Tick.perSecond)) {
                    monsters[i].wantsTransform = true
                }
            case .gnawer:
                if monsters[i].gnawerTicksLeft > 0 { monsters[i].gnawerTicksLeft -= 1 }
            }
        }

        let speed = monsterSpeed(monsters[i])
        if monsters[i].mover.isMoving {
            // A bag slid into the path: turn back.
            if let target = monsters[i].mover.target, bagIndex(reserving: target) != nil {
                monsters[i].mover.reverse()
                monsters[i].lastDirection = monsters[i].mover.direction
            }
            guard let leftover = monsters[i].mover.advance(by: speed) else { return }
            decideMonsterMove(at: i, budget: leftover)
        } else {
            decideMonsterMove(at: i, budget: speed)
        }
    }

    private func decideMonsterMove(at i: Int, budget: Int) {
        if hunt == nil {
            switch monsters[i].kind {
            case .lurker:
                if monsters[i].wantsTransform || monsters[i].stuckTicks >= MonsterRules.stuckTransformTicks {
                    beginTransform(at: i, into: .gnawer)
                    return
                }
            case .gnawer:
                if monsters[i].gnawerTicksLeft <= 0 {
                    beginTransform(at: i, into: .lurker)
                    return
                }
            }
        }

        let monster = monsters[i]
        let target: GridPoint? = player.isAlive ? player.mover.nearestCell : nil
        let blocked: (GridPoint) -> Bool = { [unowned self] p in self.bagIndex(reserving: p) != nil }
        let field: [Int]? = (monster.kind == .lurker && target != nil) ? playerDistanceField() : nil
        let situation = MonsterAI.Situation(kind: monster.kind,
                                            cell: monster.mover.cell,
                                            lastDirection: monster.lastDirection,
                                            target: target,
                                            fleeing: hunt != nil,
                                            accuracy: settings.chaseAccuracy)
        guard let direction = MonsterAI.chooseDirection(situation, terrain: terrain, distanceField: field,
                                                        isBlocked: blocked, rng: &rng) else {
            monsters[i].stuckTicks += 1
            return
        }
        monsters[i].stuckTicks = 0
        let from = monster.mover.cell
        if monster.kind == .gnawer, !terrain.isOpen(from: from, direction) {
            terrain.openPassage(from: from, direction)
        }
        monsters[i].mover.start(direction)
        monsters[i].lastDirection = direction
        if budget > 0 {
            _ = monsters[i].mover.advance(by: budget)
        }
    }

    private func beginTransform(at i: Int, into kind: MonsterKind) {
        monsters[i].state = .transforming(ticksLeft: MonsterRules.transformTicks, into: kind)
        monsters[i].wantsTransform = false
        monsters[i].stuckTicks = 0
        emit(.monsterTransforming(id: monsters[i].id, into: kind))
    }

    /// Tunnel distances from the player, computed at most once per tick.
    func playerDistanceField() -> [Int] {
        let origin = player.mover.nearestCell
        if let cache = distanceFieldCache, cache.tick == tick, cache.origin == origin {
            return cache.field
        }
        let field = MonsterAI.distanceField(from: origin, terrain: terrain) { [unowned self] p in
            self.bagIndex(reserving: p) != nil
        }
        distanceFieldCache = (tick, origin, field)
        return field
    }
}
