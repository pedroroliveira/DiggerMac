import Foundation

/// Every sound effect, synthesised from scratch.
enum SoundEffect: Hashable {
    case dig
    case emerald(step: Int)
    case emeraldStreak
    case gold
    case goldEaten
    case fire
    case reload
    case shotHit
    case wobble
    case bagFall
    case bagLand
    case bagBreak
    case monsterKilled
    case monsterCaught
    case monsterSpawn
    case monsterTransform
    case playerDeath
    case huntStart
    case huntWarning
    case huntEnd
    case extraLife
    case cherryAppear
    case levelClear
    case gameOver
    case menuMove
    case menuSelect
    case pause

    static let allCases: [SoundEffect] = (0..<8).map { .emerald(step: $0) } + [
        .dig, .emeraldStreak, .gold, .goldEaten, .fire, .reload, .shotHit, .wobble, .bagFall, .bagLand,
        .bagBreak, .monsterKilled, .monsterCaught, .monsterSpawn, .monsterTransform, .playerDeath,
        .huntStart, .huntWarning, .huntEnd, .extraLife, .cherryAppear, .levelClear, .gameOver,
        .menuMove, .menuSelect, .pause,
    ]

    /// Minimum time between two plays of the same effect.
    var minimumInterval: Double {
        switch self {
        case .dig: return 0.09
        case .emerald: return 0.03
        case .wobble, .bagFall: return 0.15
        default: return 0.02
        }
    }

    func render() -> [Float] {
        typealias S = Synth
        let hz = S.midiToHz
        switch self {
        case .dig:
            return S.tone(.noise, from: 1400, to: 500, duration: 0.05, volume: 0.16, decay: 30)
        case .emerald(let step):
            let scale = [0, 2, 4, 5, 7, 9, 11, 12]
            let n = 76 + scale[max(0, min(7, step))]
            return S.concat([S.tone(.square(duty: 0.25), from: hz(n), duration: 0.05, volume: 0.17),
                             S.tone(.square(duty: 0.25), from: hz(n + 7), duration: 0.07, volume: 0.15, decay: 18)])
        case .emeraldStreak:
            return S.arpeggio([84, 88, 91, 96, 100], noteDuration: 0.05, wave: .square(duty: 0.5), volume: 0.14)
        case .gold:
            return S.concat([S.tone(.square(duty: 0.5), from: hz(83), duration: 0.06, volume: 0.15),
                             S.tone(.square(duty: 0.5), from: hz(88), duration: 0.28, volume: 0.15, decay: 7)])
        case .goldEaten:
            return S.tone(.square(duty: 0.3), from: 320, to: 140, duration: 0.14, volume: 0.12)
        case .fire:
            return S.layered([S.tone(.square(duty: 0.5), from: 1500, to: 240, duration: 0.17, volume: 0.13),
                              S.tone(.noise, from: 6000, duration: 0.05, volume: 0.05, decay: 40)])
        case .reload:
            return S.concat([S.tone(.triangle, from: hz(81), duration: 0.05, volume: 0.3),
                             S.silence(0.03),
                             S.tone(.triangle, from: hz(88), duration: 0.09, volume: 0.3)])
        case .shotHit:
            return S.layered([S.tone(.noise, from: 2400, to: 300, duration: 0.25, volume: 0.28, decay: 12),
                              S.tone(.square(duty: 0.5), from: 220, to: 55, duration: 0.16, volume: 0.1)])
        case .wobble:
            return S.concat((0..<8).map { i in
                S.tone(.square(duty: 0.5), from: i % 2 == 0 ? 110 : 135, duration: 0.045, volume: 0.09)
            })
        case .bagFall:
            return S.tone(.square(duty: 0.25), from: 900, to: 220, duration: 0.42, volume: 0.1)
        case .bagLand:
            return S.layered([S.tone(.sine, from: 110, to: 45, duration: 0.14, volume: 0.45),
                              S.tone(.noise, from: 700, duration: 0.08, volume: 0.12, decay: 30)])
        case .bagBreak:
            let crash = S.tone(.noise, from: 3200, to: 500, duration: 0.32, volume: 0.25, decay: 9)
            var out = crash
            let jingle = S.arpeggio([100, 95, 103, 98], noteDuration: 0.045, wave: .square(duty: 0.5), volume: 0.08)
            S.mix(jingle, into: &out, at: S.samples(0.08))
            return out
        case .monsterKilled:
            return S.layered([S.tone(.square(duty: 0.5), from: 760, to: 80, duration: 0.3, volume: 0.13),
                              S.tone(.noise, from: 1500, duration: 0.12, volume: 0.1, decay: 20)])
        case .monsterCaught:
            return S.concat([S.tone(.square(duty: 0.25), from: 300, to: 1600, duration: 0.16, volume: 0.13),
                             S.tone(.square(duty: 0.25), from: hz(96), duration: 0.08, volume: 0.12)])
        case .monsterSpawn:
            return S.tone(.triangle, from: 180, to: 520, duration: 0.22, volume: 0.28, vibrato: (0.08, 24))
        case .monsterTransform:
            return S.concat((0..<6).map { i in
                S.tone(.square(duty: 0.25), from: i % 2 == 0 ? 420 : 300, duration: 0.04, volume: 0.08)
            })
        case .playerDeath:
            let fall = S.arpeggio([79, 78, 77, 76, 75, 74, 73, 72, 67], noteDuration: 0.075,
                                  wave: .square(duty: 0.5), volume: 0.14)
            return S.concat([fall, S.tone(.noise, from: 900, to: 200, duration: 0.35, volume: 0.2, decay: 6)])
        case .huntStart:
            return S.concat([S.arpeggio([72, 76, 79, 84, 88, 91], noteDuration: 0.055, wave: .square(duty: 0.5), volume: 0.13),
                             S.tone(.square(duty: 0.5), from: hz(96), duration: 0.22, volume: 0.13, decay: 5)])
        case .huntWarning:
            return S.concat([S.tone(.square(duty: 0.5), from: 1000, duration: 0.07, volume: 0.12),
                             S.silence(0.05),
                             S.tone(.square(duty: 0.5), from: 1000, duration: 0.07, volume: 0.12)])
        case .huntEnd:
            return S.arpeggio([79, 76, 72], noteDuration: 0.08, wave: .triangle, volume: 0.3)
        case .extraLife:
            let up = [84, 88, 91, 96]
            return S.arpeggio(up + up, noteDuration: 0.06, wave: .square(duty: 0.25), volume: 0.13)
        case .cherryAppear:
            return S.arpeggio([100, 95, 100, 103], noteDuration: 0.045, wave: .sine, volume: 0.22)
        case .levelClear:
            let melody = S.concat([S.arpeggio([72, 76, 79, 84], noteDuration: 0.1, wave: .square(duty: 0.5), volume: 0.13),
                                   S.silence(0.05),
                                   S.arpeggio([79, 84], noteDuration: 0.1, wave: .square(duty: 0.5), volume: 0.13),
                                   S.tone(.square(duty: 0.5), from: hz(88), duration: 0.45, volume: 0.13, decay: 3)])
            var out = melody
            S.mix(S.tone(.triangle, from: hz(48), duration: 0.5, volume: 0.25), into: &out, at: 0)
            S.mix(S.tone(.triangle, from: hz(55), duration: 0.6, volume: 0.25), into: &out, at: S.samples(0.5))
            return out
        case .gameOver:
            let notes = [(72, 0.28), (71, 0.28), (70, 0.28), (69, 0.7)]
            let lead = S.concat(notes.map { S.tone(.square(duty: 0.5), from: hz($0.0), duration: $0.1, volume: 0.12, release: 0.06) })
            var out = lead
            let bass = S.concat(notes.map { S.tone(.triangle, from: hz($0.0 - 24), duration: $0.1, volume: 0.25, release: 0.06) })
            S.mix(bass, into: &out, at: 0)
            return out
        case .menuMove:
            return S.tone(.square(duty: 0.5), from: 880, duration: 0.03, volume: 0.09)
        case .menuSelect:
            return S.tone(.square(duty: 0.5), from: 660, to: 1320, duration: 0.09, volume: 0.11)
        case .pause:
            return S.concat([S.tone(.triangle, from: hz(76), duration: 0.06, volume: 0.28),
                             S.tone(.triangle, from: hz(71), duration: 0.08, volume: 0.28)])
        }
    }
}
