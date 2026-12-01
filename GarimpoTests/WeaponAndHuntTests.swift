import XCTest

final class WeaponTests: XCTestCase {
    func testFireCreatesSingleProjectileAndStartsRecharge() {
        let sim = makeSim(TestMaps.corridor)
        sim.run(1, hold(.right))      // face right
        sim.run(15, .idle)
        let events = sim.run(1, hold(fire: true)) + sim.run(3, hold(fire: true))
        XCTAssertNotNil(sim.projectile)
        XCTAssertEqual(count(events) { $0 == .shotFired }, 1, "only one shot in flight")
        XCTAssertFalse(sim.weaponReady)
    }

    func testShotExplodesOnDirtThenRecharges() {
        let sim = makeSim(TestMaps.corridor)
        // Dig to the left edge, then shoot into the wall.
        sim.run(80, hold(.left))
        sim.run(10, .idle)
        XCTAssertEqual(sim.player.mover.cell, GridPoint(0, 5))
        XCTAssertEqual(sim.player.facing, .left)
        var events = sim.run(1, hold(fire: true))
        events += sim.run(10, .idle)
        XCTAssertNil(sim.projectile)
        XCTAssertEqual(count(events) { if case .shotExploded(_, _, false) = $0 { return true }; return false }, 1)

        let recharge = sim.settings.fireRechargeTicks
        let more = sim.run(recharge, .idle)
        XCTAssertTrue(sim.weaponReady)
        XCTAssertEqual(count(more) { $0 == .shotReloaded }, 1)
    }

    func testShotKillsMonsterInTunnel() {
        let sim = makeSim(TestMaps.corridor) { $0.totalMonsters = 5; $0.firstSpawnDelayTicks = 100_000 }
        sim.run(1, hold(.right))
        sim.run(15, .idle)
        let id = sim.placeMonster(at: GridPoint(8, 5))
        let before = sim.score.score
        var events = sim.run(1, hold(fire: true))
        events += sim.run(20, .idle)
        XCTAssertEqual(count(events) { if case .monsterKilled(id, .shot, 250, _, _) = $0 { return true }; return false }, 1)
        XCTAssertEqual(count(events) { if case .shotExploded(_, _, true) = $0 { return true }; return false }, 1)
        XCTAssertEqual(sim.score.score - before, ScoreRules.monsterKill)
        XCTAssertNil(sim.projectile)
    }

    func testRechargeOnlyRunsAfterTheShotIsGone() {
        let sim = makeSim(TestMaps.corridor)
        sim.run(1, hold(.right))
        sim.run(15, .idle)
        sim.run(1, hold(fire: true))
        XCTAssertNotNil(sim.projectile)
        let cooldown = sim.fireCooldown
        sim.run(10, .idle)
        XCTAssertNotNil(sim.projectile, "still flying down the corridor")
        XCTAssertEqual(sim.fireCooldown, cooldown, "no recharge while the shot flies")
        XCTAssertEqual(sim.weaponCharge, 0)
        sim.run(until: { $0.projectile == nil })
        sim.run(10, .idle)
        XCTAssertEqual(sim.fireCooldown, cooldown - 10)
    }
}

final class HuntTests: XCTestCase {
    /// Entry at (17,0) connected to the player's corridor.
    private let arena = [
        "..........+------M..",
        "..........|.........",
        "..........|.........",
        "..........|.........",
        "....P-----+.........",
        "....................",
        "....................",
        "....................",
        "....................",
        "....................",
        "...................E",
    ]

    private func arenaSim(total: Int) -> GameSimulation {
        makeSim(arena) {
            $0.totalMonsters = total
            $0.maxConcurrentMonsters = total
            $0.firstSpawnDelayTicks = 0
            $0.spawnIntervalTicks = 30
            $0.lurkerSpeed = 4
        }
    }

    func testCherryAppearsOnlyAfterEveryMonsterEntered() {
        let sim = arenaSim(total: 2)
        sim.run(until: { $0.spawnedMonsters == 1 })
        sim.run(5)
        XCTAssertFalse(sim.cherryVisible, "one monster still waiting")
        sim.run(until: { $0.spawnedMonsters == 2 })
        sim.run(2)
        XCTAssertTrue(sim.cherryVisible)
    }

    func testCherryStartsHuntAndMonstersCanBeCaughtWithDoublingPoints() {
        let sim = arenaSim(total: 2)
        sim.run(until: { $0.cherryVisible })
        // Collect the cherry directly by standing on its spot.
        sim.player = Player(cell: sim.map.cherrySpot)
        var events = sim.run(1)
        XCTAssertTrue(sim.isHuntActive)
        XCTAssertFalse(sim.cherryVisible)
        XCTAssertEqual(count(events) { if case .cherryCollected(_, 1000) = $0 { return true }; return false }, 1)
        XCTAssertEqual(count(events) { if case .huntStarted = $0 { return true }; return false }, 1)

        // Fleeing monsters are slower.
        if let m = sim.monsters.first {
            XCTAssertLessThan(sim.monsterSpeed(m), max(MonsterRules.minimumSpeed + 1, sim.settings.lurkerSpeed))
        }

        // Touch both monsters.
        let ids = sim.monsters.filter(\.isAlive).map(\.id)
        for i in sim.monsters.indices { sim.monsters[i].state = .active }
        var caught: [Int] = []
        for id in ids {
            guard let m = sim.monster(id), m.isAlive else { continue }
            var player = Player(cell: m.mover.nearestCell)
            player.facing = .left
            sim.player = player
            events = sim.run(1)
            for e in events {
                if case .monsterKilled(id, .eaten, let points, _, _) = e { caught.append(points) }
            }
        }
        XCTAssertEqual(caught, [200, 400])
        XCTAssertTrue(sim.player.isAlive, "contact during the hunt does not kill")
    }

    func testHuntWarnsThenEndsAndContactKillsAgain() {
        let sim = arenaSim(total: 3)
        sim.run(until: { $0.spawnedMonsters >= 1 })
        sim.run(MonsterRules.emergeTicks + 2)
        sim.debugStartHunt()
        _ = sim.drainEvents()
        let duration = sim.settings.huntDurationTicks
        var events: [GameEvent] = []
        var warnedAt: Int?
        var endedAt: Int?
        for t in 1...(duration + 5) {
            // Keep the player safely away from monsters while waiting.
            sim.player = Player(cell: GridPoint(4, 4))
            sim.step(.idle)
            for e in sim.drainEvents() {
                events.append(e)
                if e == .huntWarning { warnedAt = t }
                if e == .huntEnded { endedAt = t }
            }
        }
        XCTAssertNotNil(warnedAt)
        XCTAssertNotNil(endedAt)
        if let w = warnedAt, let e = endedAt {
            XCTAssertEqual(e - w, sim.settings.huntWarningTicks)
        }
        XCTAssertFalse(sim.isHuntActive)
        XCTAssertEqual(sim.phase, .playing)

        // Normal rules are back: contact kills.
        guard let m = sim.monsters.first(where: \.isTangible) else { return XCTFail("no monster") }
        let lives = sim.score.lives
        sim.player = Player(cell: m.mover.nearestCell)
        sim.run(1)
        XCTAssertFalse(sim.player.isAlive)
        XCTAssertEqual(sim.score.lives, lives - 1)
    }

    func testFallingBagStillKillsDuringHunt() {
        let sim = makeSim(TestMaps.playerUnderBag)
        sim.debugStartHunt()
        XCTAssertTrue(sim.isHuntActive)
        let lives = sim.score.lives
        var events: [GameEvent] = []
        for _ in 0..<200 where sim.player.isAlive {
            sim.step(hold(.up))
            events += sim.drainEvents()
        }
        XCTAssertFalse(sim.player.isAlive)
        XCTAssertEqual(sim.score.lives, lives - 1)
        XCTAssertEqual(count(events) { $0 == .playerDied }, 1)
        XCTAssertFalse(sim.isHuntActive, "death ends the hunt")
    }
}
