import XCTest

final class MonsterTests: XCTestCase {
    /// A tunnel loop away from the player, plus a corridor to the player.
    private let loop = [
        "M-+------+..........",
        "..|......|..........",
        "..|......|..........",
        "..+------+..........",
        "....................",
        "..............P.....",
        "....................",
        "....................",
        "....................",
        "....................",
        "...................E",
    ]

    func testLurkerOnlyUsesExistingTunnels() {
        let sim = makeSim(loop) { $0.totalMonsters = 5; $0.firstSpawnDelayTicks = 100_000 }
        let id = sim.placeMonster(at: GridPoint(2, 0))
        let dugBefore = sim.terrain.dugCellCount
        var previous = sim.monster(id)!.mover.cell
        for _ in 0..<1500 {
            sim.step(.idle)
            _ = sim.drainEvents()
            guard let m = sim.monster(id) else { return XCTFail("monster vanished") }
            XCTAssertEqual(m.kind, .lurker)
            XCTAssertTrue(sim.terrain.isDug(m.mover.cell))
            if let target = m.mover.target {
                XCTAssertTrue(sim.terrain.isOpen(from: m.mover.cell, m.mover.direction!), "walked through dirt")
                XCTAssertTrue(sim.terrain.isDug(target))
            }
            if m.mover.cell != previous {
                XCTAssertEqual(m.mover.cell.manhattan(to: previous), 1, "teleported")
                previous = m.mover.cell
            }
        }
        XCTAssertEqual(sim.terrain.dugCellCount, dugBefore, "lurkers never dig")
    }

    func testGnawerDigsTowardsThePlayer() {
        let sim = makeSim(loop) {
            $0.totalMonsters = 5
            $0.firstSpawnDelayTicks = 100_000
            $0.gnawerDurationTicks = 100_000
            $0.chaseAccuracy = 1
        }
        let id = sim.placeMonster(at: GridPoint(2, 3), kind: .gnawer)
        let start = sim.monster(id)!.mover.cell.manhattan(to: sim.player.mover.cell)
        let dugBefore = sim.terrain.dugCellCount
        sim.run(300, .idle)
        // It either reached the player (who then died) or is much closer.
        if sim.player.isAlive {
            let now = sim.monster(id)!.mover.cell.manhattan(to: sim.player.mover.cell)
            XCTAssertLessThan(now, start)
        }
        XCTAssertGreaterThan(sim.terrain.dugCellCount, dugBefore)
    }

    func testTransformationIntoGnawerAndBack() {
        let sim = makeSim(loop) {
            $0.totalMonsters = 5
            $0.firstSpawnDelayTicks = 100_000
            $0.transformChancePerSecond = 1000
            $0.gnawerDurationTicks = 60
        }
        let id = sim.placeMonster(at: GridPoint(2, 0))
        var transforms: [MonsterKind] = []
        var sawTransformingState = false
        for _ in 0..<400 {
            sim.step(.idle)
            for e in sim.drainEvents() {
                if case .monsterTransforming(id, let kind) = e { transforms.append(kind) }
            }
            if case .transforming = sim.monster(id)?.state { sawTransformingState = true }
        }
        XCTAssertTrue(sawTransformingState)
        XCTAssertGreaterThanOrEqual(transforms.count, 2)
        XCTAssertEqual(Array(transforms.prefix(2)), [.gnawer, .lurker])
    }

    func testStuckLurkerTurnsIntoGnawer() {
        // Single isolated tunnel cell: no way to move.
        let rows = [
            "M-..................",
            "....................",
            "....................",
            "....................",
            "....................",
            "..P.................",
            "....................",
            "....................",
            "...........+........",
            "....................",
            "...................E",
        ]
        let sim = makeSim(rows) { $0.totalMonsters = 5; $0.firstSpawnDelayTicks = 100_000 }
        let id = sim.placeMonster(at: GridPoint(11, 8))
        sim.run(MonsterRules.stuckTransformTicks + MonsterRules.transformTicks + 5, .idle)
        XCTAssertEqual(sim.monster(id)?.kind, .gnawer)
    }

    func testMonstersEnterGraduallyAndNeverOnThePlayer() {
        let rows = [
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
        let sim = makeSim(rows) {
            $0.totalMonsters = 3
            $0.maxConcurrentMonsters = 3
            $0.firstSpawnDelayTicks = 300
            $0.spawnIntervalTicks = 600
        }
        // Walk to (15,0): next to the entry at (17,0).
        sim.walkPlayer(to: GridPoint(10, 4), direction: .right)
        sim.walkPlayer(to: GridPoint(10, 0), direction: .up)
        sim.walkPlayer(to: GridPoint(15, 0), direction: .right)
        XCTAssertEqual(sim.player.mover.cell, GridPoint(15, 0))
        XCTAssertEqual(sim.spawnedMonsters, 0)
        sim.run(200, .idle)
        XCTAssertEqual(sim.spawnCooldown, 0, "the entry delay is over")
        XCTAssertEqual(sim.spawnedMonsters, 0, "entry blocked while the player is close")

        // Walk away: one monster enters at the entry point, the next waits for the interval.
        let events = sim.walkPlayer(to: GridPoint(10, 0), direction: .left)
        let entries = events.compactMap { e -> GridPoint? in
            if case .monsterEmerging(_, let cell) = e { return cell }
            return nil
        }
        XCTAssertEqual(entries, [GridPoint(17, 0)])
        XCTAssertEqual(sim.spawnedMonsters, 1)
        XCTAssertGreaterThan(sim.spawnCooldown, 0, "next entry waits for the interval")
    }

    func testMonsterChoicesAvoidBagsAndDirt() {
        var terrain = TerrainGrid()
        let c = GridPoint(5, 5)
        terrain.openPassage(from: c, .left)
        terrain.openPassage(from: c, .right)
        let blocked: (GridPoint) -> Bool = { $0 == GridPoint(6, 5) }
        let lurker = MonsterAI.options(kind: .lurker, at: c, terrain: terrain, isBlocked: blocked)
        XCTAssertEqual(lurker, [.left])
        let gnawer = MonsterAI.options(kind: .gnawer, at: c, terrain: terrain, isBlocked: blocked)
        XCTAssertEqual(Set(gnawer), [.up, .down, .left])
    }

    func testLurkerFollowsShortestTunnelRoute() {
        let sim = makeSim(TestMaps.corridor)
        let field = MonsterAI.distanceField(from: GridPoint(2, 5), terrain: sim.terrain) { _ in false }
        var rng = SplitMix64(seed: 3)
        let situation = MonsterAI.Situation(kind: .lurker, cell: GridPoint(9, 6), lastDirection: .down,
                                            target: GridPoint(2, 5), fleeing: false, accuracy: 1)
        let choice = MonsterAI.chooseDirection(situation, terrain: sim.terrain, distanceField: field,
                                               isBlocked: { _ in false }, rng: &rng)
        XCTAssertEqual(choice, .up, "turning back is fine when it is the shortest way")
    }

    func testSimulationIsDeterministicForTheSameSeed() {
        func snapshot() -> [GridPoint] {
            let map = TestMaps.map(TestMaps.corridor)
            let sim = GameSimulation(maps: [map], seed: 77)
            for t in 0..<1500 { sim.step(t % 200 < 100 ? hold(.left) : hold(.right)) }
            return sim.monsters.map(\.mover.cell) + [sim.player.mover.cell]
        }
        XCTAssertEqual(snapshot(), snapshot())
    }
}
