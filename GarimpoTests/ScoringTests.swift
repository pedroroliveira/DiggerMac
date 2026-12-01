import XCTest

final class ScoringTests: XCTestCase {
    func testEmeraldIsWorth25() {
        var keeper = ScoreKeeper()
        let r = keeper.collectEmerald(atTick: 10)
        XCTAssertEqual(r.points, 25)
        XCTAssertEqual(r.streakBonus, 0)
        XCTAssertEqual(keeper.score, 25)
    }

    func testEightEmeraldsInARowGiveBonusOnTheEighth() {
        var keeper = ScoreKeeper()
        var bonuses: [Int] = []
        for i in 0..<8 {
            bonuses.append(keeper.collectEmerald(atTick: 100 + i * 20).streakBonus)
        }
        XCTAssertEqual(bonuses, [0, 0, 0, 0, 0, 0, 0, 250])
        XCTAssertEqual(keeper.score, 8 * 25 + 250)
        // The streak restarts: the next bonus needs eight more.
        for i in 8..<15 {
            XCTAssertEqual(keeper.collectEmerald(atTick: 100 + i * 20).streakBonus, 0)
        }
        XCTAssertEqual(keeper.collectEmerald(atTick: 100 + 15 * 20).streakBonus, 250)
    }

    func testSlowCollectionBreaksTheStreak() {
        var keeper = ScoreKeeper()
        for i in 0..<7 { _ = keeper.collectEmerald(atTick: i * 10) }
        let late = keeper.collectEmerald(atTick: 60 + ScoreRules.emeraldStreakWindowTicks + 1)
        XCTAssertEqual(late.streakBonus, 0)
        XCTAssertEqual(late.streakPosition, 1)
    }

    func testLosingALifeBreaksTheStreak() {
        var keeper = ScoreKeeper()
        for i in 0..<7 { _ = keeper.collectEmerald(atTick: i * 10) }
        keeper.loseLife()
        XCTAssertEqual(keeper.collectEmerald(atTick: 75).streakPosition, 1)
    }

    func testStreakInsideTheSimulation() {
        let rows = [
            "M-..................",
            "....................",
            "....................",
            "....................",
            "....................",
            "..PEEEEEEEEE........",
            "....................",
            "....................",
            "....................",
            "....................",
            "...................E",
        ]
        let sim = makeSim(rows)
        let events = sim.run(9 * 21, hold(.right))
        let collected = count(events) { if case .emeraldCollected = $0 { return true }; return false }
        XCTAssertEqual(collected, 9)
        XCTAssertEqual(count(events) { if case .emeraldStreakBonus(250) = $0 { return true }; return false }, 1)
        XCTAssertEqual(sim.score.score, 9 * 25 + 250)
    }

    func testExtraLifeEveryTwentyThousand() {
        var keeper = ScoreKeeper()
        XCTAssertEqual(keeper.lives, 3)
        XCTAssertEqual(keeper.add(19_975), 0)
        XCTAssertEqual(keeper.add(25), 1)
        XCTAssertEqual(keeper.lives, 4)
        XCTAssertEqual(keeper.add(40_000), 2, "crossing two thresholds at once grants two lives")
        XCTAssertEqual(keeper.lives, 6)
    }

    func testLivesAreCapped() {
        var keeper = ScoreKeeper()
        keeper.add(20_000 * 20)
        XCTAssertEqual(keeper.lives, ScoreRules.maxLives)
    }

    func testHuntChainDoubles() {
        XCTAssertEqual((0..<5).map(ScoreRules.huntPoints(forCatch:)), [200, 400, 800, 1600, 3200])
    }

    func testCentralizedValues() {
        XCTAssertEqual(ScoreRules.emerald, 25)
        XCTAssertEqual(ScoreRules.emeraldStreakBonus, 250)
        XCTAssertEqual(ScoreRules.emeraldStreakLength, 8)
        XCTAssertEqual(ScoreRules.gold, 500)
        XCTAssertEqual(ScoreRules.monsterKill, 250)
        XCTAssertEqual(ScoreRules.cherry, 1000)
        XCTAssertEqual(ScoreRules.extraLifeEvery, 20_000)
        XCTAssertEqual(ScoreRules.startingLives, 3)
    }
}
