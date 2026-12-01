import Foundation

/// Input sampled for one simulation tick.
struct TickInput: Equatable {
    /// Held directions, most recently pressed first.
    var directions: [Direction]
    var fire: Bool

    init(directions: [Direction] = [], fire: Bool = false) {
        self.directions = directions
        self.fire = fire
    }

    static let idle = TickInput()
}

/// The whole game state and rules, free of any rendering code.
///
/// Every call to `step(_:)` advances exactly one fixed tick (1/60 s). The systems live in
/// separate files as extensions: `PlayerSystem`, `BagSystem`, `MonsterSystem`, `ProjectileSystem`.
/// The order inside a tick is fixed so outcomes are deterministic:
/// bags → player → weapon → monsters → projectile → pickups → contacts → gold → cherry/hunt → level end.
final class GameSimulation {
    enum Phase: Equatable {
        case intro(ticksLeft: Int)
        case playing
        case dying(ticksLeft: Int)
        case cleared(ticksLeft: Int)
        case gameOver
    }

    let maps: [LevelMap]
    let settingsAdjuster: ((inout LevelSettings) -> Void)?
    var rng: SplitMix64

    // Level
    var levelNumber = 1
    /// Increments on every level load (lets the renderer rebuild even when reloading a level).
    var levelLoadSerial = 0
    var settings: LevelSettings
    var map: LevelMap
    var phase: Phase = .intro(ticksLeft: PhaseRules.introTicks)
    var introIsRespawn = false
    /// Ticks since the simulation was created (all phases).
    var tick = 0
    /// Ticks spent in `.playing` on the current level.
    var levelTick = 0

    // World
    var terrain = TerrainGrid()
    var emeralds: Set<GridPoint> = []
    var bags: [Bag] = []
    var goldPiles: [GoldPile] = []
    var monsters: [Monster] = []
    var player: Player
    var projectile: Projectile?
    var fireCooldown = 0
    var score = ScoreKeeper()

    // Monster bookkeeping
    var spawnedMonsters = 0
    var killedMonsters = 0
    var spawnCooldown = 0
    var nextSpawnPointIndex = 0

    // Cherry & hunt
    var cherryVisible = false
    var cherryCooldown = 0
    var hunt: HuntState?

    var nextEntityID = 1
    var pendingEvents: [GameEvent] = []
    var distanceFieldCache: (tick: Int, origin: GridPoint, field: [Int])?

    init(maps: [LevelMap],
         startLevel: Int = 1,
         seed: UInt64 = 0x6A72_696D_706F,
         settingsAdjuster: ((inout LevelSettings) -> Void)? = nil) {
        precondition(!maps.isEmpty, "GameSimulation needs at least one map")
        self.maps = maps
        self.settingsAdjuster = settingsAdjuster
        self.rng = SplitMix64(seed: seed)
        self.settings = LevelSettings.forLevel(max(1, startLevel))
        self.map = maps[0]
        self.player = Player(cell: maps[0].playerStart)
        loadLevel(max(1, startLevel))
    }

    // MARK: - Derived state

    var mapIndex: Int { (levelNumber - 1) % maps.count }
    var isHuntActive: Bool { hunt != nil }
    var aliveMonsterCount: Int { monsters.reduce(0) { $0 + ($1.isAlive ? 1 : 0) } }
    var weaponReady: Bool { projectile == nil && fireCooldown == 0 }
    var allMonstersEntered: Bool { settings.totalMonsters > 0 && spawnedMonsters >= settings.totalMonsters }
    var monstersWaiting: Int { settings.totalMonsters - spawnedMonsters }
    var isPlaying: Bool { phase == .playing }

    // MARK: - Events

    func emit(_ event: GameEvent) {
        pendingEvents.append(event)
    }

    func drainEvents() -> [GameEvent] {
        defer { pendingEvents.removeAll(keepingCapacity: true) }
        return pendingEvents
    }

    func makeID() -> Int {
        defer { nextEntityID += 1 }
        return nextEntityID
    }

    func emitExtraLives(_ count: Int) {
        for _ in 0..<max(0, count) {
            emit(.extraLife(lives: score.lives))
        }
    }

    // MARK: - Level loading

    func loadLevel(_ number: Int) {
        levelNumber = max(1, number)
        levelLoadSerial += 1
        var s = LevelSettings.forLevel(levelNumber)
        settingsAdjuster?(&s)
        settings = s
        map = maps[(levelNumber - 1) % maps.count]
        terrain = map.makeTerrain()
        emeralds = map.emeralds
        bags = map.bags.map { Bag(id: makeID(), mover: GridMover(cell: $0), state: .resting) }
        goldPiles = []
        monsters = []
        player = Player(cell: map.playerStart)
        projectile = nil
        fireCooldown = 0
        spawnedMonsters = 0
        killedMonsters = 0
        spawnCooldown = settings.firstSpawnDelayTicks
        nextSpawnPointIndex = 0
        cherryVisible = false
        cherryCooldown = 0
        hunt = nil
        levelTick = 0
        distanceFieldCache = nil
        score.breakStreak()
        introIsRespawn = false
        phase = .intro(ticksLeft: PhaseRules.introTicks)
        emit(.levelStarted(level: levelNumber))
    }

    // MARK: - Tick

    func step(_ input: TickInput) {
        tick += 1
        switch phase {
        case .intro(let left):
            phase = left <= 1 ? .playing : .intro(ticksLeft: left - 1)
        case .playing:
            stepPlaying(input)
        case .dying(let left):
            // Bags keep settling and gold keeps ageing while the death animation plays.
            updateBags()
            updateGold()
            if left <= 1 {
                finishDeath()
            } else if case .dying = phase {
                phase = .dying(ticksLeft: left - 1)
            }
        case .cleared(let left):
            if left <= 1 {
                loadLevel(levelNumber + 1)
            } else {
                phase = .cleared(ticksLeft: left - 1)
            }
        case .gameOver:
            break
        }
    }

    private func stepPlaying(_ input: TickInput) {
        levelTick += 1
        updateBags()
        updatePlayer(input)
        updateWeapon(input)
        updateMonsters()
        updateProjectile()
        resolvePickups()
        resolveContacts()
        updateGold()
        updateCherryAndHunt()
        checkLevelComplete()
    }

    // MARK: - Pickups & contacts

    func resolvePickups() {
        if player.isAlive, phase == .playing {
            let cell = player.mover.nearestCell
            if emeralds.remove(cell) != nil {
                let result = score.collectEmerald(atTick: levelTick)
                emit(.emeraldCollected(cell, points: result.points, streakPosition: result.streakPosition))
                if result.streakBonus > 0 {
                    emit(.emeraldStreakBonus(points: result.streakBonus))
                }
                emitExtraLives(result.extraLives)
            }
            if let g = goldIndex(at: cell) {
                goldPiles.remove(at: g)
                let lives = score.add(ScoreRules.gold)
                emit(.goldCollected(cell, points: ScoreRules.gold))
                emitExtraLives(lives)
            }
            if cherryVisible, cell == map.cherrySpot {
                cherryVisible = false
                cherryCooldown = settings.cherryRespawnTicks
                let lives = score.add(ScoreRules.cherry)
                emit(.cherryCollected(cell, points: ScoreRules.cherry))
                emitExtraLives(lives)
                startHunt()
            }
        }

        // Monsters eat exposed gold; diggers destroy the emeralds in their way.
        for m in monsters where m.isAlive {
            if case .emerging = m.state { continue }
            let cell = m.mover.nearestCell
            if let g = goldIndex(at: cell) {
                goldPiles.remove(at: g)
                emit(.goldEaten(cell))
            }
            if m.kind == .gnawer, emeralds.remove(cell) != nil {
                emit(.emeraldDestroyed(cell))
            }
        }
    }

    func resolveContacts() {
        guard player.isAlive, phase == .playing else { return }
        let limit = PlayerRules.contactDistancePixels * GridSpec.unitsPerPixel
        let px = player.mover.unitX
        let py = player.mover.unitY
        for id in monsters.map(\.id) {
            guard let i = monsters.firstIndex(where: { $0.id == id }), monsters[i].isTangible else { continue }
            let dx = abs(monsters[i].mover.unitX - px)
            let dy = abs(monsters[i].mover.unitY - py)
            guard dx < limit, dy < limit else { continue }
            if var h = hunt {
                let points = ScoreRules.huntPoints(forCatch: h.catches)
                h.catches += 1
                hunt = h
                killMonster(at: i, cause: .eaten, points: points)
            } else {
                killPlayer()
                return
            }
        }
    }

    func killMonster(at index: Int, cause: KillCause, points: Int = ScoreRules.monsterKill) {
        guard monsters.indices.contains(index), monsters[index].isAlive else { return }
        monsters[index].state = .dying(ticksLeft: MonsterRules.dyingTicks, cause: cause)
        killedMonsters += 1
        let lives = score.add(points)
        emit(.monsterKilled(id: monsters[index].id, cause: cause, points: points,
                            unitX: monsters[index].mover.unitX, unitY: monsters[index].mover.unitY))
        emitExtraLives(lives)
    }

    // MARK: - Death & respawn

    /// Kills the player. Guarded so that several hazards in the same tick cost one life only.
    func killPlayer() {
        guard player.isAlive, phase == .playing else { return }
        player.isAlive = false
        player.pushingBagID = nil
        score.loseLife()
        projectile = nil
        if hunt != nil {
            hunt = nil
            emit(.huntEnded)
        }
        phase = .dying(ticksLeft: PlayerRules.deathTicks)
        emit(.playerDied)
    }

    /// After the death animation: either game over, or a safe respawn.
    ///
    /// Respawn policy: monsters still alive go back to the entry queue (they are not counted as
    /// killed) and start re-entering after a grace period; any bag still moving is settled; the
    /// player reappears at the start cell or the nearest safe cell. Score, collected emeralds and
    /// dug tunnels are kept.
    func finishDeath() {
        if score.lives <= 0 {
            phase = .gameOver
            emit(.gameOver)
            return
        }
        let returning = monsters.filter(\.isAlive).count
        spawnedMonsters = max(0, spawnedMonsters - returning)
        monsters.removeAll()
        projectile = nil
        stabilizeBags()
        let cell = safeRespawnCell()
        terrain.dig(cell)
        player = Player(cell: cell)
        fireCooldown = 0
        spawnCooldown = MonsterRules.respawnGraceTicks
        distanceFieldCache = nil
        introIsRespawn = true
        phase = .intro(ticksLeft: PhaseRules.respawnIntroTicks)
        emit(.playerRespawned)
    }

    func safeRespawnCell() -> GridPoint {
        func isSafe(_ p: GridPoint) -> Bool {
            guard bagIndex(reserving: p) == nil else { return false }
            let above = p.moved(.up)
            if GridSpec.contains(above), bagIndex(reserving: above) != nil { return false }
            return true
        }
        let start = map.playerStart
        if isSafe(start) { return start }
        let maxDistance = GridSpec.cols + GridSpec.rows
        for distance in 1...maxDistance {
            let ring = GridSpec.allPoints.filter { $0.manhattan(to: start) == distance }
            if let dug = ring.first(where: { terrain.isDug($0) && isSafe($0) }) { return dug }
            if let any = ring.first(where: isSafe) { return any }
        }
        return start
    }

    // MARK: - Cherry & hunt

    func startHunt() {
        hunt = HuntState(ticksLeft: settings.huntDurationTicks)
        for i in monsters.indices {
            monsters[i].lastDirection = nil   // allow an immediate about-turn to flee
            monsters[i].wantsTransform = false
        }
        emit(.huntStarted(durationTicks: settings.huntDurationTicks))
    }

    func endHunt() {
        guard hunt != nil else { return }
        hunt = nil
        for i in monsters.indices {
            monsters[i].lastDirection = nil   // free to turn and chase again
        }
        emit(.huntEnded)
    }

    func updateCherryAndHunt() {
        if var h = hunt {
            h.ticksLeft -= 1
            if !h.warned, h.ticksLeft <= settings.huntWarningTicks {
                h.warned = true
                emit(.huntWarning)
            }
            hunt = h
            if h.ticksLeft <= 0 { endHunt() }
        }

        if cherryVisible, !allMonstersEntered {
            cherryVisible = false
        }
        guard !cherryVisible, hunt == nil, phase == .playing else { return }
        if cherryCooldown > 0 {
            cherryCooldown -= 1
        } else if allMonstersEntered, aliveMonsterCount > 0 {
            cherryVisible = true
            emit(.cherryAppeared(map.cherrySpot))
        }
    }

    // MARK: - Level completion

    /// The level ends when no emerald is left, or when every monster planned for the level has
    /// been eliminated — monsters still waiting to enter count as remaining.
    func checkLevelComplete() {
        guard phase == .playing, player.isAlive else { return }
        let allEliminated = settings.totalMonsters > 0 && killedMonsters >= settings.totalMonsters
        guard emeralds.isEmpty || allEliminated else { return }
        projectile = nil
        if hunt != nil {
            hunt = nil
            emit(.huntEnded)
        }
        phase = .cleared(ticksLeft: PhaseRules.clearedTicks)
        emit(.levelCleared(level: levelNumber))
    }

    // MARK: - Gold

    func goldIndex(at cell: GridPoint) -> Int? {
        goldPiles.firstIndex { $0.cell == cell }
    }

    func addGold(at cell: GridPoint) {
        if let i = goldIndex(at: cell) {
            goldPiles[i].ticksLeft = BagRules.goldLifetimeTicks
        } else {
            goldPiles.append(GoldPile(cell: cell, ticksLeft: BagRules.goldLifetimeTicks))
        }
    }

    func updateGold() {
        guard !goldPiles.isEmpty else { return }
        for i in goldPiles.indices {
            goldPiles[i].ticksLeft -= 1
            goldPiles[i].age += 1
        }
        let expired = goldPiles.filter { $0.ticksLeft <= 0 }
        guard !expired.isEmpty else { return }
        goldPiles.removeAll { $0.ticksLeft <= 0 }
        for g in expired { emit(.goldExpired(g.cell)) }
    }

    // MARK: - Debug helpers (also used by tests)

    func skipIntro() {
        if case .intro = phase { phase = .playing }
    }

    func debugLoadLevel(_ number: Int) {
        loadLevel(number)
    }

    func debugStartHunt() {
        guard phase == .playing else { return }
        if hunt == nil { startHunt() }
    }

    func debugKillPlayer() {
        killPlayer()
    }
}
