import Foundation

/// The simulation runs at a fixed 60 ticks per second, independent of the display rate.
enum Tick {
    static let perSecond = 60

    static func from(seconds: Double) -> Int {
        Int((seconds * Double(perSecond)).rounded())
    }
}

/// Every scoring value lives here.
///
/// **Emerald streak rule:** each emerald collected no more than
/// `emeraldStreakWindowTicks` (1.1 s) after the previous one extends the streak; a longer gap
/// restarts the count at 1, and losing a life resets it to 0. When the count reaches
/// `emeraldStreakLength` (8) the player earns `emeraldStreakBonus` (+250) on top of the 25 points
/// of that eighth emerald, and the count goes back to zero, so the next bonus needs 8 more.
enum ScoreRules {
    static let emerald = 25
    static let emeraldStreakLength = 8
    static let emeraldStreakBonus = 250
    static let emeraldStreakWindowTicks = Tick.from(seconds: 1.1)
    static let gold = 500
    static let monsterKill = 250
    static let cherry = 1000
    /// Monsters caught by contact during the hunt: 200, 400, 800, 1600...
    static let huntChainBase = 200
    static let huntChainMaxDoublings = 10
    static let extraLifeEvery = 20_000
    /// Total lives at the start, including the one in play.
    static let startingLives = 3
    static let maxLives = 9

    static func huntPoints(forCatch index: Int) -> Int {
        huntChainBase << min(max(index, 0), huntChainMaxDoublings)
    }
}

enum PlayerRules {
    /// Units per tick (16 units = 1 px). 16 → one cell every 16 ticks.
    static let walkSpeed = 16
    static let digSpeed = 13
    static let pushSpeed = 12
    static let contactDistancePixels = 10
    static let deathTicks = Tick.from(seconds: 2.2)
}

enum BagRules {
    /// Time a bag shakes after losing support before it starts falling.
    static let wobbleTicks = Tick.from(seconds: 0.6)
    static let fallSpeed = 32
    /// A bag that falls this many cells or more bursts when it lands.
    static let breakDistanceCells = 2
    /// How long exposed gold stays on the ground.
    static let goldLifetimeTicks = Tick.from(seconds: 10)
    /// Exposed gold blinks during its last seconds.
    static let goldWarningTicks = Tick.from(seconds: 3)
    static let crushHorizontalPixels = 12
    static let crushVerticalPixels = 14
    /// Upper bound for the post-death settling loop.
    static let stabilizeMaxTicks = 900
}

enum MonsterRules {
    static let emergeTicks = Tick.from(seconds: 0.6)
    static let transformTicks = Tick.from(seconds: 0.5)
    static let dyingTicks = Tick.from(seconds: 0.5)
    /// A tunnel monster that cannot move for this long turns into a digger.
    static let stuckTransformTicks = Tick.from(seconds: 1.5)
    static let minSpawnDistanceToPlayer = 3
    static let respawnGraceTicks = Tick.from(seconds: 2.5)
    static let minimumSpeed = 4
}

enum ProjectileRules {
    static let speed = 48
    /// Distance from the projectile center to its leading edge.
    static let radiusUnits = 3 * GridSpec.unitsPerPixel
    static let hitDistancePixels = 10
}

enum PhaseRules {
    static let introTicks = Tick.from(seconds: 1.8)
    static let respawnIntroTicks = Tick.from(seconds: 1.2)
    static let clearedTicks = Tick.from(seconds: 2.5)
}

/// Difficulty knobs for one level. Maps repeat after the last one, while the difficulty keeps
/// climbing until `difficultyCap`.
struct LevelSettings: Equatable {
    var levelNumber: Int
    var totalMonsters: Int
    var maxConcurrentMonsters: Int
    var firstSpawnDelayTicks: Int
    var spawnIntervalTicks: Int
    /// Speeds in units per tick (the player walks at 16).
    var lurkerSpeed: Int
    var gnawerSpeed: Int
    var fleeSpeedPercent: Int
    var transformChancePerSecond: Double
    var gnawerDurationTicks: Int
    /// Probability that a monster takes the "smart" choice at an intersection.
    var chaseAccuracy: Double
    var huntDurationTicks: Int
    var huntWarningTicks: Int
    var cherryRespawnTicks: Int
    var fireRechargeTicks: Int

    static let difficultyCap = 16

    static func forLevel(_ level: Int) -> LevelSettings {
        let d = max(0, min(level, difficultyCap) - 1)
        return LevelSettings(
            levelNumber: level,
            totalMonsters: min(5 + d, 14),
            maxConcurrentMonsters: min(3 + d / 3, 6),
            firstSpawnDelayTicks: Tick.from(seconds: 1.5),
            spawnIntervalTicks: max(Tick.from(seconds: 1.2), Tick.from(seconds: 4.5) - d * 12),
            lurkerSpeed: min(10 + d / 2, 16),
            gnawerSpeed: min(8 + d / 2, 14),
            fleeSpeedPercent: 70,
            transformChancePerSecond: min(0.03 + 0.012 * Double(d), 0.2),
            gnawerDurationTicks: min(Tick.from(seconds: 5) + d * 20, Tick.from(seconds: 10)),
            chaseAccuracy: min(0.6 + 0.025 * Double(d), 0.95),
            huntDurationTicks: max(Tick.from(seconds: 6), Tick.from(seconds: 12) - d * 24),
            huntWarningTicks: Tick.from(seconds: 2),
            cherryRespawnTicks: Tick.from(seconds: 15),
            fireRechargeTicks: min(Tick.from(seconds: 3) + d * 12, Tick.from(seconds: 6))
        )
    }
}
