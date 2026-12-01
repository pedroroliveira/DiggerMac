import Foundation

/// Score, lives and the emerald streak. See `ScoreRules` for the values and the streak rule.
struct ScoreKeeper: Equatable {
    private(set) var score = 0
    private(set) var lives = ScoreRules.startingLives
    private(set) var nextExtraLifeAt = ScoreRules.extraLifeEvery
    private(set) var emeraldStreak = 0
    private(set) var lastEmeraldTick: Int?

    struct EmeraldResult: Equatable {
        var points: Int
        var streakBonus: Int
        /// Position of this emerald in the current streak (1...8).
        var streakPosition: Int
        var extraLives: Int
    }

    /// Adds points and returns how many extra lives were awarded.
    @discardableResult
    mutating func add(_ points: Int) -> Int {
        guard points > 0 else { return 0 }
        score += points
        var gained = 0
        while score >= nextExtraLifeAt {
            nextExtraLifeAt += ScoreRules.extraLifeEvery
            if lives < ScoreRules.maxLives {
                lives += 1
                gained += 1
            }
        }
        return gained
    }

    mutating func collectEmerald(atTick tick: Int) -> EmeraldResult {
        if let last = lastEmeraldTick, tick - last <= ScoreRules.emeraldStreakWindowTicks {
            emeraldStreak += 1
        } else {
            emeraldStreak = 1
        }
        lastEmeraldTick = tick
        let position = emeraldStreak
        var bonus = 0
        if emeraldStreak >= ScoreRules.emeraldStreakLength {
            bonus = ScoreRules.emeraldStreakBonus
            emeraldStreak = 0
        }
        let lives = add(ScoreRules.emerald + bonus)
        return EmeraldResult(points: ScoreRules.emerald, streakBonus: bonus, streakPosition: position, extraLives: lives)
    }

    mutating func breakStreak() {
        emeraldStreak = 0
        lastEmeraldTick = nil
    }

    /// Consumes exactly one life. Returns `true` while lives remain.
    @discardableResult
    mutating func loseLife() -> Bool {
        lives = max(0, lives - 1)
        breakStreak()
        return lives > 0
    }
}
