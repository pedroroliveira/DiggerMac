import Foundation

/// Original retro loops written for Garimpo, rendered to samples at launch.
enum MusicTrack: Equatable {
    case none
    case main
    case hunt
}

enum MusicComposer {
    /// Tracks use one token per eighth note: a note name ("E5"), "-" to hold, "." for a rest.
    struct Voice {
        var pattern: String
        var wave: Synth.Wave
        var volume: Double
    }

    static func render(_ track: MusicTrack) -> [Float] {
        switch track {
        case .none: return []
        case .main: return mainTheme()
        case .hunt: return huntTheme()
        }
    }

    static func mainTheme() -> [Float] {
        let melody = """
        E5 G5 C6 G5 E5 D5 C5 D5  E5 - A5 - C6 B5 A5 G5
        F5 A5 C6 A5 G5 F5 E5 F5  G5 - D5 - G5 F5 E5 D5
        C6 - B5 - A5 - G5 -      A5 G5 E5 - C5 D5 E5 -
        F5 - E5 - D5 - C5 D5     B4 - D5 - G5 - . .
        """
        let bass = """
        C3 C4 C3 C4 C3 C4 C3 C4  A2 A3 A2 A3 A2 A3 A2 A3
        F2 F3 F2 F3 F2 F3 F2 F3  G2 G3 G2 G3 G2 G3 G2 G3
        C3 C4 C3 C4 C3 C4 C3 C4  A2 A3 A2 A3 A2 A3 A2 A3
        F2 F3 F2 F3 F2 F3 F2 F3  G2 G3 G2 G3 G2 B2 D3 G2
        """
        return renderSong(stepDuration: 60.0 / 138.0 / 2.0,
                          voices: [Voice(pattern: melody, wave: .square(duty: 0.25), volume: 0.075),
                                   Voice(pattern: bass, wave: .triangle, volume: 0.16)],
                          hats: true)
    }

    static func huntTheme() -> [Float] {
        let melody = """
        A5 E5 C5 E5 A5 E5 C6 E5  F5 C5 A4 C5 F5 C5 A5 C5
        G5 E5 C5 E5 G5 E5 C6 E5  G5 D5 B4 D5 G5 D5 B5 D5
        """
        let bass = """
        A2 A3 A2 A3 A2 A3 A2 A3  F2 F3 F2 F3 F2 F3 F2 F3
        C3 C4 C3 C4 C3 C4 C3 C4  G2 G3 G2 G3 G2 G3 G2 G3
        """
        return renderSong(stepDuration: 60.0 / 172.0 / 2.0,
                          voices: [Voice(pattern: melody, wave: .square(duty: 0.5), volume: 0.06),
                                   Voice(pattern: bass, wave: .triangle, volume: 0.16)],
                          hats: true)
    }

    private static func renderSong(stepDuration: Double, voices: [Voice], hats: Bool) -> [Float] {
        let parsed = voices.map { parse($0.pattern) }
        let steps = parsed.map(\.count).max() ?? 0
        let stepSamples = Synth.samples(stepDuration)
        var out = [Float](repeating: 0, count: steps * stepSamples)

        for (voice, events) in zip(voices, parsed) {
            var i = 0
            while i < events.count {
                guard let note = events[i] ?? nil else { i += 1; continue }
                var length = 1
                while i + length < events.count, case .some(.none) = events[i + length] { length += 1 }
                let duration = Double(length) * stepDuration * 0.92
                let samples = Synth.tone(voice.wave, from: Synth.midiToHz(note), duration: duration,
                                         volume: voice.volume, attack: 0.005, release: 0.04)
                Synth.mix(samples, into: &out, at: i * stepSamples)
                i += length
            }
        }
        if hats {
            for step in 0..<steps {
                let volume = step % 2 == 0 ? 0.035 : 0.02
                let hat = Synth.tone(.noise, from: 9000, duration: 0.03, volume: volume, decay: 60,
                                     seed: UInt32(truncatingIfNeeded: 0x9E37 &+ step &* 31))
                Synth.mix(hat, into: &out, at: step * stepSamples)
            }
        }
        out = Array(out.prefix(steps * stepSamples))
        return Synth.clip(out)
    }

    /// `nil` = rest, `.some(nil)` = hold previous note, `.some(n)` = new note.
    private static func parse(_ pattern: String) -> [Int??] {
        pattern.split(whereSeparator: { $0 == " " || $0 == "\n" }).map { token -> Int?? in
            switch token {
            case ".": return nil
            case "-": return .some(nil)
            default: return .some(Synth.note(String(token)))
            }
        }
    }
}
