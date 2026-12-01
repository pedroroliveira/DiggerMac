import XCTest

final class LevelFlowTests: XCTestCase {
    private let oneEmerald = [
        "M-..................",
        "....................",
        "....................",
        "....................",
        "....................",
        "..PE................",
        "....................",
        "....................",
        "....................",
        "....................",
        "....................",
    ]

    func testStartsWithThreeLivesIncludingTheActiveOne() {
        let sim = makeSim(TestMaps.corridor)
        XCTAssertEqual(sim.score.lives, 3)
        XCTAssertTrue(sim.player.isAlive)
    }

    func testEachDeathConsumesExactlyOneLife() {
        let sim = makeSim(TestMaps.corridor)
        // Two hazards in the same tick must cost one life.
        sim.killPlayer()
        sim.killPlayer()
        XCTAssertEqual(sim.score.lives, 2)
        XCTAssertEqual(sim.drainEvents().filter { $0 == .playerDied }.count, 1)
    }

    func testMonsterContactAndBagCrushInSameTickCostOneLife() {
        let sim = makeSim(TestMaps.playerUnderBag) { $0.totalMonsters = 5; $0.firstSpawnDelayTicks = 100_000 }
        // Get under the bag and wait for it to start falling, then put a monster on the player.
        var events: [GameEvent] = []
        for _ in 0..<200 where sim.player.isAlive {
            if sim.bags.first?.isFalling == true, sim.monsters.isEmpty {
                sim.placeMonster(at: sim.player.mover.nearestCell)
            }
            sim.step(hold(.up))
            events += sim.drainEvents()
        }
        XCTAssertFalse(sim.player.isAlive)
        XCTAssertEqual(sim.score.lives, 2)
        XCTAssertEqual(events.filter { $0 == .playerDied }.count, 1)
    }

    func testGameOverAfterThreeDeaths() {
        let sim = makeSim(TestMaps.corridor)
        var events: [GameEvent] = []
        for life in 0..<3 {
            sim.skipIntro()
            XCTAssertEqual(sim.phase, .playing, "life \(life)")
            sim.killPlayer()
            events += sim.run(PlayerRules.deathTicks + 1)
        }
        XCTAssertEqual(sim.phase, .gameOver)
        XCTAssertEqual(sim.score.lives, 0)
        XCTAssertEqual(events.filter { $0 == .gameOver }.count, 1)
        XCTAssertEqual(events.filter { $0 == .playerRespawned }.count, 2)
    }

    func testRespawnKeepsProgressAndReturnsMonstersToTheQueue() {
        let sim = makeSim(TestMaps.corridor) { $0.totalMonsters = 6; $0.firstSpawnDelayTicks = 100_000 }
        sim.run(60, hold(.left))               // dig a little
        let dug = sim.terrain.dugCellCount
        sim.score.add(1234)
        let score = sim.score.score
        sim.placeMonster(at: GridPoint(9, 7))
        sim.placeMonster(at: GridPoint(8, 5))
        if let i = sim.monsters.indices.last { sim.killMonster(at: i, cause: .shot) }
        let killed = sim.killedMonsters
        XCTAssertEqual(sim.spawnedMonsters, 2)

        sim.killPlayer()
        sim.run(PlayerRules.deathTicks + 1)
        if case .intro = sim.phase {} else { XCTFail("expected the respawn intro, got \(sim.phase)") }
        XCTAssertTrue(sim.introIsRespawn)
        XCTAssertTrue(sim.player.isAlive)
        XCTAssertEqual(sim.player.mover.cell, sim.map.playerStart)
        XCTAssertEqual(sim.score.score, score + ScoreRules.monsterKill, "score kept")
        XCTAssertEqual(sim.terrain.dugCellCount, dug, "tunnels kept")
        XCTAssertEqual(sim.killedMonsters, killed, "kills kept")
        XCTAssertEqual(sim.spawnedMonsters, 1, "the surviving monster goes back to the queue")
        XCTAssertTrue(sim.monsters.isEmpty)
        XCTAssertGreaterThan(sim.spawnCooldown, 0, "grace period before monsters re-enter")
    }

    func testRespawnAvoidsCellsBlockedByBags() {
        let sim = makeSim(TestMaps.corridor)
        XCTAssertEqual(sim.safeRespawnCell(), GridPoint(2, 5))
        // A bag ended up right above the start cell during play: respawning there is unsafe.
        sim.bags.append(Bag(id: 999, mover: GridMover(cell: GridPoint(2, 4)), state: .resting))
        let cell = sim.safeRespawnCell()
        XCTAssertNotEqual(cell, GridPoint(2, 5))
        XCTAssertNil(sim.bagIndex(reserving: cell))
        XCTAssertNil(sim.bagIndex(reserving: cell.moved(.up)))
        XCTAssertTrue(sim.terrain.isDug(cell), "prefers an existing tunnel")
    }

    func testLevelCompletesWhenNoEmeraldsRemain() {
        let sim = makeSim(oneEmerald)
        let events = sim.run(25, hold(.right))
        XCTAssertTrue(sim.emeralds.isEmpty)
        XCTAssertEqual(events.filter { if case .levelCleared(1) = $0 { return true }; return false }.count, 1)
        if case .cleared = sim.phase {} else { XCTFail("expected cleared, got \(sim.phase)") }
        sim.run(PhaseRules.clearedTicks + 1)
        XCTAssertEqual(sim.levelNumber, 2)
        XCTAssertEqual(sim.score.score, ScoreRules.emerald, "score carries over")
        XCTAssertEqual(sim.emeralds.count, 1, "map reloaded (only one map: it repeats)")
    }

    func testLevelNeedsWaitingMonstersToo() {
        let sim = makeSim(TestMaps.corridor) {
            $0.totalMonsters = 2
            $0.maxConcurrentMonsters = 1
            $0.firstSpawnDelayTicks = 0
            $0.spawnIntervalTicks = 200
        }
        sim.run(until: { $0.spawnedMonsters == 1 })
        sim.killMonster(at: 0, cause: .shot)
        sim.run(MonsterRules.dyingTicks + 2)
        XCTAssertTrue(sim.monsters.isEmpty, "no monster on screen")
        XCTAssertEqual(sim.phase, .playing, "one monster still waiting to enter")

        sim.run(until: { $0.spawnedMonsters == 2 })
        XCTAssertEqual(sim.phase, .playing)
        let i = sim.monsters.firstIndex(where: \.isAlive)!
        sim.killMonster(at: i, cause: .bag)
        let events = sim.run(1)
        XCTAssertEqual(events.filter { if case .levelCleared = $0 { return true }; return false }.count, 1)
    }

    func testNoCompletionBeforeMonstersEnter() {
        let sim = makeSim(TestMaps.corridor) { $0.totalMonsters = 3; $0.firstSpawnDelayTicks = 200 }
        sim.run(150)
        XCTAssertEqual(sim.spawnedMonsters, 0)
        XCTAssertEqual(sim.phase, .playing)
    }

    func testDifficultyGrowsAndIsCapped() {
        let l1 = LevelSettings.forLevel(1)
        let l8 = LevelSettings.forLevel(8)
        let l40 = LevelSettings.forLevel(40)
        XCTAssertGreaterThan(l8.totalMonsters, l1.totalMonsters)
        XCTAssertGreaterThan(l8.lurkerSpeed, l1.lurkerSpeed)
        XCTAssertLessThan(l8.spawnIntervalTicks, l1.spawnIntervalTicks)
        XCTAssertGreaterThan(l8.transformChancePerSecond, l1.transformChancePerSecond)
        XCTAssertLessThanOrEqual(l40.lurkerSpeed, PlayerRules.walkSpeed)
        XCTAssertEqual(l40, { var s = LevelSettings.forLevel(LevelSettings.difficultyCap); s.levelNumber = 40; return s }())
    }

    func testMapsRepeatAfterTheLastOne() {
        let maps = [TestMaps.map(TestMaps.corridor, name: "A"), TestMaps.map(oneEmerald, name: "B")]
        let sim = GameSimulation(maps: maps, startLevel: 3)
        XCTAssertEqual(sim.map.name, "A")
        sim.debugLoadLevel(4)
        XCTAssertEqual(sim.map.name, "B")
    }

    func testNewGameAfterGameOverIsClean() {
        let sim = makeSim(TestMaps.corridor)
        for _ in 0..<3 {
            sim.skipIntro()
            sim.killPlayer()
            sim.run(PlayerRules.deathTicks + 1)
        }
        XCTAssertEqual(sim.phase, .gameOver)
        let fresh = GameSimulation(maps: sim.maps)
        XCTAssertEqual(fresh.score.score, 0)
        XCTAssertEqual(fresh.score.lives, 3)
        XCTAssertEqual(fresh.levelNumber, 1)
        XCTAssertTrue(fresh.monsters.isEmpty)
        XCTAssertNil(fresh.projectile)
        XCTAssertEqual(fresh.terrain, sim.maps[0].makeTerrain())
    }
}
