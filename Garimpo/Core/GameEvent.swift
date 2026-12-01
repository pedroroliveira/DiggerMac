import Foundation

/// Things that happened during a tick. The presentation layer turns them into sounds and
/// effects; tests use them to check that each event is reported exactly once.
enum GameEvent: Equatable {
    case levelStarted(level: Int)
    case playerDug(GridPoint)
    case emeraldCollected(GridPoint, points: Int, streakPosition: Int)
    case emeraldStreakBonus(points: Int)
    case emeraldDestroyed(GridPoint)
    case goldCollected(GridPoint, points: Int)
    case goldEaten(GridPoint)
    case goldExpired(GridPoint)
    case bagPushed(bagID: Int)
    case bagWobbling(bagID: Int)
    case bagFalling(bagID: Int)
    case bagLanded(bagID: Int)
    case bagBroke(bagID: Int, at: GridPoint)
    case shotFired
    case shotReloaded
    case shotExploded(unitX: Int, unitY: Int, hitMonster: Bool)
    case monsterEmerging(id: Int, at: GridPoint)
    case monsterTransforming(id: Int, into: MonsterKind)
    case monsterKilled(id: Int, cause: KillCause, points: Int, unitX: Int, unitY: Int)
    case playerDied
    case playerRespawned
    case extraLife(lives: Int)
    case cherryAppeared(GridPoint)
    case cherryCollected(GridPoint, points: Int)
    case huntStarted(durationTicks: Int)
    case huntWarning
    case huntEnded
    case levelCleared(level: Int)
    case gameOver
}
