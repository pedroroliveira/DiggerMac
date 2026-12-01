import XCTest

final class BagTests: XCTestCase {
    private let pushRow = [
        "M-..................",
        "....................",
        "....................",
        "....................",
        "....................",
        "..PB................",
        "....................",
        "....................",
        "....................",
        "....................",
        "...................E",
    ]

    func testPushBagHorizontally() {
        let sim = makeSim(pushRow)
        XCTAssertEqual(sim.bags.count, 1)
        let events = sim.run(21, hold(.right)) + sim.run(1, .idle)
        XCTAssertEqual(sim.bags[0].mover.cell, GridPoint(4, 5))
        XCTAssertEqual(sim.bags[0].state, .resting)
        XCTAssertEqual(sim.player.mover.cell, GridPoint(3, 5))
        XCTAssertEqual(count(events) { if case .bagPushed = $0 { return true }; return false }, 1)
        XCTAssertTrue(sim.terrain.isDug(GridPoint(4, 5)), "a pushed bag digs its way")
    }

    func testContinuousPushMovesBagSeveralCells() {
        let sim = makeSim(pushRow)
        // 3 cells at 12 units/tick = 64 ticks; release one tick early so no 4th push starts.
        sim.run(63, hold(.right))
        sim.run(30, .idle)
        XCTAssertEqual(sim.bags[0].mover.cell, GridPoint(6, 5))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(5, 5))
    }

    func testPushBlockedByAnotherBag() {
        var rows = pushRow
        rows[5] = "..PBB..............."
        let sim = makeSim(rows)
        sim.run(60, hold(.right))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(2, 5))
        XCTAssertEqual(sim.bags.map(\.mover.cell), [GridPoint(3, 5), GridPoint(4, 5)])
    }

    func testPushBlockedByBorderAndEmerald() {
        var rows = pushRow
        rows[5] = "..PBE..............."
        let sim = makeSim(rows)
        sim.run(60, hold(.right))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(2, 5), "emerald blocks the bag")

        var edge = pushRow
        edge[5] = "..................PB"
        let sim2 = makeSim(edge)
        sim2.run(60, hold(.right))
        XCTAssertEqual(sim2.player.mover.cell, GridPoint(18, 5), "border blocks the bag")
        XCTAssertEqual(sim2.bags[0].mover.cell, GridPoint(19, 5))
    }

    func testBagBlocksVerticalMovement() {
        var rows = pushRow
        rows[4] = "...P................"
        rows[5] = "...B................"
        let sim = makeSim(rows)
        sim.run(60, hold(.down))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(3, 4))
        XCTAssertFalse(sim.player.mover.isMoving)
        XCTAssertEqual(sim.bags[0].state, .resting)
    }

    func testPushIsBlockedByMonster() {
        var rows = pushRow
        rows[5] = "..PB-------+........"
        let sim = makeSim(rows) { $0.totalMonsters = 5; $0.firstSpawnDelayTicks = 100_000 }
        sim.placeMonster(at: GridPoint(4, 5))
        XCTAssertFalse(sim.canPushBag(at: 0, .right))
    }

    func testBagWobblesThenFallsAndBreaksIntoGold() {
        let sim = makeSim(TestMaps.bagOverShaft)
        var events: [GameEvent] = []
        var sawWobble = false
        for _ in 0..<400 {
            sim.step(hold(.right))
            events += sim.drainEvents()
            if case .wobbling = sim.bags.first?.state { sawWobble = true }
        }
        XCTAssertTrue(sawWobble)
        XCTAssertEqual(count(events) { if case .bagWobbling = $0 { return true }; return false }, 1)
        XCTAssertEqual(count(events) { if case .bagFalling = $0 { return true }; return false }, 1)
        XCTAssertEqual(count(events) { if case .bagBroke(_, GridPoint(5, 9)) = $0 { return true }; return false }, 1)
        XCTAssertTrue(sim.bags.isEmpty)
        XCTAssertEqual(sim.goldPiles.map(\.cell), [GridPoint(5, 9)])
        XCTAssertTrue(sim.player.isAlive, "the player escaped during the wobble")
    }

    func testWobbleDelaysTheFall() {
        let sim = makeSim(TestMaps.bagOverShaft)
        let ticks = sim.run(until: { s in if case .wobbling = s.bags[0].state { return true }; return false },
                            input: hold(.right))
        XCTAssertNotNil(ticks)
        let startY = sim.bags[0].mover.unitY
        sim.run(BagRules.wobbleTicks - 2, hold(.right))
        XCTAssertEqual(sim.bags[0].mover.unitY, startY, "no movement while wobbling")
        sim.run(4, hold(.right))
        XCTAssertGreaterThan(sim.bags[0].mover.unitY, startY)
    }

    func testShortFallStabilizesWithoutBreaking() {
        let sim = makeSim(TestMaps.bagOverDirt)
        let events = sim.run(400, hold(.right))
        XCTAssertEqual(sim.bags.count, 1)
        XCTAssertEqual(sim.bags[0].mover.cell, GridPoint(5, 4))
        XCTAssertEqual(sim.bags[0].state, .resting)
        XCTAssertTrue(sim.goldPiles.isEmpty)
        XCTAssertEqual(count(events) { if case .bagLanded = $0 { return true }; return false }, 1)
        XCTAssertEqual(count(events) { if case .bagBroke = $0 { return true }; return false }, 0)
    }

    func testGoldCanBeCollectedOnceForFivehundred() {
        let sim = makeSim(TestMaps.bagOverShaft)
        sim.run(400, hold(.right))
        sim.run(30, .idle)
        XCTAssertEqual(sim.goldPiles.count, 1)
        // Move the pile onto the tunnel right behind the player.
        let behind = sim.player.mover.cell.moved(.left)
        sim.goldPiles[0] = GoldPile(cell: behind, ticksLeft: 500)
        let before = sim.score.score
        let events = sim.run(40, hold(.left))
        XCTAssertEqual(sim.score.score - before, ScoreRules.gold)
        XCTAssertEqual(count(events) { if case .goldCollected = $0 { return true }; return false }, 1)
        XCTAssertTrue(sim.goldPiles.isEmpty)
    }

    func testExposedGoldExpires() {
        let sim = makeSim(TestMaps.bagOverShaft)
        sim.run(400, hold(.right))
        XCTAssertEqual(sim.goldPiles.count, 1)
        let left = sim.goldPiles[0].ticksLeft
        let events = sim.run(left + 1, .idle)
        XCTAssertTrue(sim.goldPiles.isEmpty)
        XCTAssertEqual(count(events) { if case .goldExpired = $0 { return true }; return false }, 1)
    }

    func testFallingBagCrushesMonsterOnceAndScoresOnce() {
        let sim = makeSim(TestMaps.bagOverShaft) { $0.totalMonsters = 5; $0.firstSpawnDelayTicks = 100_000 }
        let id = sim.placeMonster(at: GridPoint(5, 8))
        let before = sim.score.score
        let events = sim.run(400, hold(.right))
        let kills = events.filter { if case .monsterKilled(id, .bag, _, _, _) = $0 { return true }; return false }
        XCTAssertEqual(kills.count, 1)
        XCTAssertEqual(sim.killedMonsters, 1)
        // 250 for the monster; emeralds are not on this path.
        XCTAssertEqual(sim.score.score - before, ScoreRules.monsterKill)
    }

    func testMonsterEatsExposedGold() {
        let sim = makeSim(TestMaps.bagOverShaft) {
            $0.totalMonsters = 5
            $0.firstSpawnDelayTicks = 100_000
            $0.chaseAccuracy = 0   // wander, so it does not just follow the player
        }
        sim.run(400, hold(.right))
        XCTAssertEqual(sim.goldPiles.count, 1)
        sim.goldPiles[0].ticksLeft = 5000
        let id = sim.placeMonster(at: GridPoint(5, 8))
        if let i = sim.monsters.firstIndex(where: { $0.id == id }) {
            sim.monsters[i].lastDirection = .down   // heading towards the gold
        }
        var eaten = false
        for _ in 0..<900 where !eaten {
            sim.step(.idle)
            eaten = sim.drainEvents().contains { if case .goldEaten = $0 { return true }; return false }
        }
        XCTAssertTrue(eaten)
        XCTAssertTrue(sim.goldPiles.isEmpty)
    }

    func testStackedBagsNeverOverlap() {
        let sim = makeSim(TestMaps.stackedBags)
        var events: [GameEvent] = []
        for tick in 0..<700 {
            sim.step(hold(.right))
            events += sim.drainEvents()
            if sim.bags.count == 2 {
                let a = sim.bags[0], b = sim.bags[1]
                XCTAssertTrue(Set(a.mover.occupiedCells).isDisjoint(with: b.mover.occupiedCells), "overlap at tick \(tick)")
                XCTAssertGreaterThanOrEqual(abs(a.mover.unitY - b.mover.unitY), GridSpec.unitsPerCell)
            }
        }
        XCTAssertEqual(count(events) { if case .bagFalling = $0 { return true }; return false }, 2)
        XCTAssertEqual(count(events) { if case .bagBroke = $0 { return true }; return false }, 2)
        XCTAssertEqual(sim.goldPiles.count, 1, "both bags burst on the same bottom cell")
    }

    func testBagFallOrderIsDeterministic() {
        func run() -> [GameEvent] {
            let sim = makeSim(TestMaps.stackedBags)
            return sim.run(700, hold(.right))
        }
        XCTAssertEqual(run(), run())
    }
}
