import XCTest

/// The core simulation sources are compiled directly into this test bundle (no app host),
/// so these tests run headless and fast.
enum TestMaps {
    static func map(_ rows: [String], name: String = "Teste", file: StaticString = #filePath, line: UInt = #line) -> LevelMap {
        let text = "name: \(name)\nmap:\n" + rows.joined(separator: "\n")
        do {
            return try MapParser.parse(text, source: name)
        } catch {
            XCTFail("invalid test map: \(error)", file: file, line: line)
            fatalError("invalid test map")
        }
    }

    /// Long tunnel on row 5 from the player start (2,5) to (9,5), then down to (9,7).
    static let corridor = [
        "M-..................",
        "....................",
        "....................",
        "....................",
        "....................",
        "..P------+..........",
        ".........|..........",
        ".........|..........",
        "....................",
        "....................",
        "...................E",
    ]

    /// Bag at (5,3) over a vertical shaft (5,5)...(5,9); the player starts at (3,4).
    static let bagOverShaft = [
        "M-..................",
        "....................",
        "....................",
        ".....B..............",
        "...P................",
        ".....|..............",
        ".....|..............",
        ".....|..............",
        ".....|..............",
        ".....|..............",
        "...................E",
    ]

    /// Bag at (5,3) resting on dirt with dirt below as well (short fall).
    static let bagOverDirt = [
        "M-..................",
        "....................",
        "....................",
        ".....B..............",
        "...P................",
        "....................",
        "....................",
        "....................",
        "....................",
        "....................",
        "...................E",
    ]

    /// Two stacked bags at (5,1) and (5,2) above a shaft; player at (3,3).
    static let stackedBags = [
        "M-..................",
        ".....B..............",
        ".....B..............",
        "...P................",
        ".....|..............",
        ".....|..............",
        ".....|..............",
        ".....|..............",
        ".....|..............",
        ".....|..............",
        "...................E",
    ]

    /// Player standing in a shaft right under a bag: digging up drops it on the player.
    static let playerUnderBag = [
        "M-..................",
        "....................",
        "....................",
        ".....B..............",
        "....................",
        ".....|..............",
        ".....P..............",
        "....................",
        "....................",
        "....................",
        "...................E",
    ]
}

/// Builds a simulation already in the `.playing` phase, with no monsters unless configured.
func makeSim(_ rows: [String], seed: UInt64 = 1, adjust: ((inout LevelSettings) -> Void)? = nil) -> GameSimulation {
    let sim = GameSimulation(maps: [TestMaps.map(rows)], seed: seed) { settings in
        settings.totalMonsters = 0
        settings.transformChancePerSecond = 0
        adjust?(&settings)
    }
    sim.skipIntro()
    _ = sim.drainEvents()
    return sim
}

extension GameSimulation {
    /// Runs ticks and returns every event emitted meanwhile.
    @discardableResult
    func run(_ ticks: Int, _ input: TickInput = .idle) -> [GameEvent] {
        var events: [GameEvent] = []
        for _ in 0..<ticks {
            step(input)
            events += drainEvents()
        }
        return events
    }

    /// Runs until `condition` holds; returns the number of ticks or nil on timeout.
    @discardableResult
    func run(until condition: (GameSimulation) -> Bool, max: Int = 3000, input: TickInput = .idle,
             each: ((GameSimulation) -> Void)? = nil) -> Int? {
        for t in 0..<max {
            if condition(self) { return t }
            step(input)
            _ = drainEvents()
            each?(self)
        }
        return condition(self) ? max : nil
    }

    /// Holds `direction` and releases it on the tick the player reaches `target`, so the
    /// player ends up resting exactly there (a held key would otherwise chain the next move).
    @discardableResult
    func walkPlayer(to target: GridPoint, direction: Direction, max: Int = 1500) -> [GameEvent] {
        var events: [GameEvent] = []
        for _ in 0..<max {
            let m = player.mover
            if m.cell == target, !m.isMoving { break }
            let arriving = m.target == target && m.progress + player.moveSpeed >= GridSpec.unitsPerCell
            step(arriving ? .idle : TickInput(directions: [direction]))
            events += drainEvents()
        }
        return events
    }

    /// Places an already active monster (used to set up AI and collision scenarios).
    @discardableResult
    func placeMonster(at cell: GridPoint, kind: MonsterKind = .lurker, active: Bool = true) -> Int {
        let id = spawnMonster(at: cell, kind: kind)
        if active, let i = monsters.firstIndex(where: { $0.id == id }) {
            monsters[i].state = .active
        }
        _ = drainEvents()
        return id
    }

    func monster(_ id: Int) -> Monster? { monsters.first { $0.id == id } }
}

func hold(_ directions: Direction..., fire: Bool = false) -> TickInput {
    TickInput(directions: directions, fire: fire)
}

func count(_ events: [GameEvent], where predicate: (GameEvent) -> Bool) -> Int {
    events.filter(predicate).count
}
