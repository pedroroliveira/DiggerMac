import XCTest

final class MapTests: XCTestCase {
    private let valid = [
        "M-..................",
        "....................",
        "..B.................",
        "....................",
        "....................",
        "..P------+..........",
        ".........|..........",
        "....................",
        "....................",
        "....................",
        "...................E",
    ]

    private func parse(_ rows: [String], header: String = "name: X\nmap:\n") throws -> LevelMap {
        try MapParser.parse(header + rows.joined(separator: "\n"), source: "t")
    }

    private func assertRejects(_ rows: [String], contains fragment: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try parse(rows), file: file, line: line) { error in
            let text = (error as? MapLoadError)?.message ?? "\(error)"
            XCTAssertTrue(text.contains(fragment), "\"\(text)\" should mention \"\(fragment)\"", file: file, line: line)
        }
    }

    func testBundledMapsAreAllValid() throws {
        let bundle = Bundle(for: MapTests.self)
        let dir = try XCTUnwrap(MapLibrary.bundledDirectory(in: bundle), "Maps folder missing from the test bundle")
        let result = MapLibrary.loadMaps(from: dir)
        XCTAssertEqual(result.errors, [])
        XCTAssertGreaterThanOrEqual(result.maps.count, 8)
        XCTAssertEqual(Set(result.maps.map(\.name)).count, result.maps.count, "unique names")
        for map in result.maps {
            XCTAssertFalse(map.emeralds.isEmpty, map.name)
            XCTAssertFalse(map.bags.isEmpty, map.name)
            let sim = GameSimulation(maps: [map], seed: 5)
            sim.skipIntro()
            sim.run(5)
            XCTAssertTrue(sim.bags.allSatisfy { $0.state == .resting }, "\(map.name): every bag starts supported")
        }
    }

    func testParsesLegendSymbols() throws {
        let map = try parse(valid)
        XCTAssertEqual(map.playerStart, GridPoint(2, 5))
        XCTAssertEqual(map.spawnPoints, [GridPoint(0, 0)])
        XCTAssertEqual(map.cherrySpot, GridPoint(0, 0), "defaults to the first entry")
        XCTAssertEqual(map.bags, [GridPoint(2, 2)])
        XCTAssertEqual(map.emeralds, [GridPoint(19, 10)])
        let terrain = map.makeTerrain()
        XCTAssertTrue(terrain.isOpen(from: GridPoint(8, 5), .right))
        XCTAssertTrue(terrain.isOpen(from: GridPoint(9, 5), .down))
        XCTAssertFalse(terrain.isOpen(from: GridPoint(8, 5), .down))
    }

    func testParallelCorridorsStaySeparate() throws {
        var rows = valid
        rows[6] = "...------|.........."
        let terrain = try parse(rows).makeTerrain()
        XCTAssertTrue(terrain.isDug(GridPoint(4, 6)))
        XCTAssertFalse(terrain.isOpen(from: GridPoint(4, 5), .down), "'-' above '-' do not connect")
    }

    func testRejectsWrongWidth() {
        var rows = valid
        rows[3] = "..................."
        assertRejects(rows, contains: "20 colunas")
    }

    func testRejectsWrongHeight() {
        assertRejects(Array(valid.prefix(10)), contains: "11 linhas")
    }

    func testRejectsUnknownSymbol() {
        var rows = valid
        rows[4] = "....X..............."
        assertRejects(rows, contains: "símbolo desconhecido")
    }

    func testRejectsMissingOrDuplicatePlayer() {
        var none = valid
        none[5] = "...-------+" + String(repeating: ".", count: 9)
        assertRejects(none, contains: "'P'")
        var two = valid
        two[8] = "P" + String(repeating: ".", count: 19)
        assertRejects(two, contains: "'P'")
    }

    func testRejectsMissingEntryAndEntryTooClose() {
        var none = valid
        none[0] = "--.................."
        assertRejects(none, contains: "'M'")
        var close = valid
        close[5] = "..P--M---+.........."
        assertRejects(close, contains: "muito perto")
    }

    func testRejectsIsolatedEntry() {
        var rows = valid
        rows[0] = "M..................."
        assertRejects(rows, contains: "não se conecta")
    }

    func testRejectsUnsupportedBag() {
        var rows = valid
        rows[4] = "...B................"
        assertRejects(rows, contains: "sem apoio")
    }

    func testRejectsMapWithoutEmeralds() {
        var rows = valid
        rows[10] = "...................."
        assertRejects(rows, contains: "esmeralda")
    }

    func testRejectsMissingGridSection() {
        XCTAssertThrowsError(try MapParser.parse("name: X\n", source: "t"))
        XCTAssertThrowsError(try MapParser.parse("name: X\npalette: 9\nmap:\n" + valid.joined(separator: "\n"), source: "t"))
    }
}

final class PersistenceTests: XCTestCase {
    private var suiteName = ""
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "garimpo.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testRankingKeepsTopTenSortedAndPersists() {
        let table = HighScoreTable(defaults: defaults)
        XCTAssertTrue(table.entries.isEmpty)
        for i in 1...12 {
            table.record(HighScoreEntry(initials: "p\(i)", score: i * 1000, level: i, date: Date()))
        }
        XCTAssertEqual(table.entries.count, 10)
        XCTAssertEqual(table.entries.map(\.score), (3...12).reversed().map { $0 * 1000 })
        XCTAssertEqual(table.entries.first?.initials, "P12")

        let reloaded = HighScoreTable(defaults: defaults)
        XCTAssertEqual(reloaded.entries, table.entries)
        XCTAssertEqual(reloaded.topScore, 12_000)
    }

    func testQualificationAndRank() {
        let table = HighScoreTable(defaults: defaults)
        XCTAssertFalse(table.qualifies(0))
        for i in 1...10 { table.record(HighScoreEntry(initials: "AAA", score: i * 100, level: 1, date: Date())) }
        XCTAssertFalse(table.qualifies(100))
        XCTAssertTrue(table.qualifies(101))
        XCTAssertEqual(table.record(HighScoreEntry(initials: "new", score: 550, level: 2, date: Date())), 5)
        XCTAssertNil(table.record(HighScoreEntry(initials: "low", score: 50, level: 1, date: Date())))
    }

    func testInitialsAreSanitized() {
        XCTAssertEqual(HighScoreTable.sanitizeInitials("ab"), "AB-")
        XCTAssertEqual(HighScoreTable.sanitizeInitials("j.k!l?m"), "JKL")
        XCTAssertEqual(HighScoreTable.sanitizeInitials("..."), "???")
    }

    func testPreferencesPersist() {
        let store = PreferencesStore(defaults: defaults)
        XCTAssertEqual(store.preferences, GamePreferences())
        var p = store.preferences
        p.isMuted = true
        p.musicEnabled = false
        p.adjustMasterVolume(by: -0.3)
        store.preferences = p
        let reloaded = PreferencesStore(defaults: defaults)
        XCTAssertTrue(reloaded.preferences.isMuted)
        XCTAssertFalse(reloaded.preferences.musicEnabled)
        XCTAssertEqual(reloaded.preferences.masterVolume, 0.5, accuracy: 0.0001)
    }

    func testVolumeIsClamped() {
        var p = GamePreferences()
        for _ in 0..<20 { p.adjustMasterVolume(by: 0.1) }
        XCTAssertEqual(p.masterVolume, 1)
        for _ in 0..<20 { p.adjustMasterVolume(by: -0.1) }
        XCTAssertEqual(p.masterVolume, 0)
    }
}
