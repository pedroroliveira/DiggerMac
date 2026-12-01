import XCTest

final class MovementTests: XCTestCase {
    func testWalkingThroughTunnelTakesSixteenTicksPerCell() {
        let sim = makeSim(TestMaps.corridor)
        XCTAssertEqual(sim.player.mover.cell, GridPoint(2, 5))
        sim.run(15, hold(.right))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(2, 5), "still travelling")
        sim.run(1, hold(.right))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(3, 5))
    }

    func testDiggingOpensTerrainAndIsSlower() {
        let sim = makeSim(TestMaps.corridor)
        let target = GridPoint(1, 5)
        XCTAssertFalse(sim.terrain.isDug(target))
        let events = sim.run(1, hold(.left))
        XCTAssertTrue(sim.terrain.isDug(target), "terrain is dug as soon as the move starts")
        XCTAssertTrue(sim.terrain.isOpen(from: GridPoint(2, 5), .left))
        XCTAssertEqual(count(events) { if case .playerDug(target) = $0 { return true }; return false }, 1)
        XCTAssertTrue(sim.player.isDigging)

        sim.run(18, hold(.left))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(2, 5), "digging needs more than 16 ticks")
        sim.run(1, .idle)
        XCTAssertEqual(sim.player.mover.cell, target)
        XCTAssertFalse(sim.player.mover.isMoving)
    }

    func testDugTerrainStaysDug() {
        let sim = makeSim(TestMaps.corridor)
        sim.run(20, hold(.left))
        sim.run(20, hold(.right))
        sim.run(200, .idle)
        XCTAssertTrue(sim.terrain.isDug(GridPoint(1, 5)))
        XCTAssertTrue(sim.terrain.isOpen(from: GridPoint(1, 5), .right))
    }

    func testCannotLeaveTheField() {
        let sim = makeSim(TestMaps.corridor)
        sim.run(80, hold(.left))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(0, 5))
        XCTAssertFalse(sim.player.mover.isMoving)
        sim.run(30, hold(.left))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(0, 5))
        XCTAssertEqual(sim.player.facing, .left)
    }

    func testNoDiagonalMovementEvenWithTwoKeysHeld() {
        let sim = makeSim(TestMaps.corridor)
        for tick in 0..<400 {
            let input = tick < 200 ? hold(.down, .right) : hold(.up, .left)
            sim.step(input)
            let half = GridSpec.unitsPerCell / 2
            let onColumnLine = (sim.player.mover.unitX - half) % GridSpec.unitsPerCell == 0
            let onRowLine = (sim.player.mover.unitY - half) % GridSpec.unitsPerCell == 0
            XCTAssertTrue(onColumnLine || onRowLine, "off-grid position at tick \(tick)")
        }
    }

    func testPerpendicularTurnIsBufferedUntilCellCenter() {
        let sim = makeSim(TestMaps.corridor)
        // Six cells right, plus half a cell: between (8,5) and (9,5).
        sim.run(16 * 6 + 8, hold(.right))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(8, 5))
        XCTAssertEqual(sim.player.mover.direction, .right)
        let dugBefore = sim.terrain.dugCellCount
        sim.run(8, hold(.down))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(9, 5), "kept going to the junction")
        XCTAssertEqual(sim.player.mover.direction, .down, "turned at the junction")
        sim.run(16, hold(.down))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(9, 6))
        XCTAssertEqual(sim.terrain.dugCellCount, dugBefore, "followed the existing tunnel")
    }

    func testOppositeDirectionReversesImmediately() {
        let sim = makeSim(TestMaps.corridor)
        sim.run(8, hold(.right))
        let x = sim.player.mover.unitX
        sim.run(1, hold(.left))
        XCTAssertLessThan(sim.player.mover.unitX, x)
        XCTAssertEqual(sim.player.facing, .left)
    }

    func testMostRecentKeyWinsAndBlockedKeyFallsBackToOtherHeldKey() {
        let sim = makeSim(TestMaps.corridor)
        // At (2,5): up is dirt (dig) so it is possible; make "up" blocked by the border instead.
        sim.run(80, hold(.left))
        XCTAssertEqual(sim.player.mover.cell, GridPoint(0, 5))
        // Most recent = left (blocked by border), older = down → goes down.
        sim.run(1, hold(.left, .down))
        XCTAssertEqual(sim.player.mover.direction, .down)
    }

    func testTerrainGridPassages() {
        var terrain = TerrainGrid()
        let a = GridPoint(3, 3)
        XCTAssertFalse(terrain.isOpen(from: a, .right))
        terrain.openPassage(from: a, .right)
        XCTAssertTrue(terrain.isDug(a))
        XCTAssertTrue(terrain.isDug(GridPoint(4, 3)))
        XCTAssertTrue(terrain.isOpen(from: a, .right))
        XCTAssertTrue(terrain.isOpen(from: GridPoint(4, 3), .left))
        XCTAssertFalse(terrain.isOpen(from: a, .down))
        terrain.openPassage(from: GridPoint(0, 0), .left) // out of bounds: ignored
        XCTAssertFalse(terrain.isDug(GridPoint(0, 0)))
    }

    func testGridGeometryRoundTrip() {
        XCTAssertEqual(GridGeometry.scenePoint(center: GridPoint(0, 0)), CGPoint(x: 8, y: 168))
        XCTAssertEqual(GridGeometry.scenePoint(center: GridPoint(19, 10)), CGPoint(x: 312, y: 8))
        for p in GridSpec.allPoints {
            XCTAssertEqual(GridGeometry.cell(atScenePoint: GridGeometry.scenePoint(center: p)), p)
        }
        XCTAssertNil(GridGeometry.cell(atScenePoint: CGPoint(x: 10, y: 190)), "HUD area is not part of the mine")
    }
}
