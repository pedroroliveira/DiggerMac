import XCTest

/// Pause and focus loss: everything time-based must freeze together.
final class SessionTests: XCTestCase {
    private let frame = GameSession.tickDuration

    private func session(_ rows: [String], adjust: ((inout LevelSettings) -> Void)? = nil) -> GameSession {
        GameSession(simulation: makeSim(rows, adjust: adjust))
    }

    func testFixedTimestepIsIndependentOfFrameRate() {
        let s60 = session(TestMaps.corridor)
        let s120 = session(TestMaps.corridor)
        let s30 = session(TestMaps.corridor)
        for _ in 0..<120 { s60.advance(by: frame) }
        for _ in 0..<240 { s120.advance(by: frame / 2) }
        for _ in 0..<60 { s30.advance(by: frame * 2) }
        XCTAssertEqual(s60.simulation.tick, 120)
        XCTAssertEqual(s120.simulation.tick, 120)
        XCTAssertEqual(s30.simulation.tick, 120)
    }

    func testHugeFrameGapIsClamped() {
        let s = session(TestMaps.corridor)
        let ticks = s.advance(by: 5)
        XCTAssertLessThanOrEqual(ticks, GameSession.maxTicksPerFrame)
    }

    func testPauseFreezesFallingBag() {
        let s = session(TestMaps.stackedBags)
        s.input.pressDirection(.right, source: 1)
        var guardFrames = 0
        while s.simulation.bags.first(where: \.isFalling) == nil, guardFrames < 2000 {
            s.advance(by: frame)
            guardFrames += 1
        }
        XCTAssertNotNil(s.simulation.bags.first(where: \.isFalling))
        let bagsBefore = s.simulation.bags
        let tick = s.simulation.tick
        s.pause()
        for _ in 0..<120 { s.advance(by: frame) }
        XCTAssertEqual(s.simulation.tick, tick)
        XCTAssertEqual(s.simulation.bags, bagsBefore)
        s.resume()
        for _ in 0..<4 { s.advance(by: frame) }
        XCTAssertNotEqual(s.simulation.bags, bagsBefore, "the fall continues after resuming")
    }

    func testFocusLossDuringShotFreezesProjectileAndRecharge() {
        let s = session(TestMaps.corridor)
        s.input.pressDirection(.right, source: 1)
        for _ in 0..<16 { s.advance(by: frame) }
        s.input.releaseDirection(source: 1)
        s.input.pressFire(source: 2)
        s.advance(by: frame)
        XCTAssertNotNil(s.simulation.projectile)
        let shot = s.simulation.projectile
        let cooldown = s.simulation.fireCooldown

        s.input.pressDirection(.left, source: 3)
        s.handleFocusLoss()
        XCTAssertTrue(s.isPaused)
        XCTAssertTrue(s.input.heldDirections.isEmpty, "held keys forgotten")
        XCTAssertFalse(s.input.isFireHeld)
        for _ in 0..<300 { s.advance(by: frame) }
        XCTAssertEqual(s.simulation.projectile, shot)
        XCTAssertEqual(s.simulation.fireCooldown, cooldown)

        let target = s.simulation.player.mover.target ?? s.simulation.player.mover.cell
        s.resume()
        s.advance(by: frame)
        XCTAssertNotEqual(s.simulation.projectile, shot)
        // The cell move in progress finishes, but the cleared keys cause no further movement.
        for _ in 0..<60 { s.advance(by: frame) }
        XCTAssertEqual(s.simulation.player.mover.cell, target)
        XCTAssertFalse(s.simulation.player.mover.isMoving, "no phantom movement after focus returns")
    }

    func testFocusLossDuringHuntFreezesItsTimer() {
        let s = session(TestMaps.corridor)
        s.simulation.debugStartHunt()
        for _ in 0..<30 { s.advance(by: frame) }
        let left = s.simulation.hunt?.ticksLeft
        XCTAssertNotNil(left)
        s.handleFocusLoss()
        for _ in 0..<600 { s.advance(by: frame) }
        XCTAssertEqual(s.simulation.hunt?.ticksLeft, left)
        s.resume()
        for _ in 0..<10 { s.advance(by: frame) }
        XCTAssertEqual(s.simulation.hunt?.ticksLeft, left.map { $0 - 10 })
    }

    func testInputStateTracksSourcesAndRecency() {
        let input = InputState()
        input.pressDirection(.right, source: 124)
        input.pressDirection(.up, source: 126)
        XCTAssertEqual(input.heldDirections, [.up, .right])
        input.pressDirection(.right, source: 2)          // D key, same direction
        XCTAssertEqual(input.heldDirections, [.right, .up])
        input.releaseDirection(source: 124)
        XCTAssertEqual(input.heldDirections, [.right, .up], "D is still held")
        input.releaseDirection(source: 2)
        XCTAssertEqual(input.heldDirections, [.up])

        // A tap shorter than a tick still fires once.
        input.pressFire(source: 49)
        input.releaseFire(source: 49)
        XCTAssertTrue(input.makeTickInput().fire)
        input.endTick()
        XCTAssertFalse(input.makeTickInput().fire)
    }
}
