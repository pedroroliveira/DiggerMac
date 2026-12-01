import Foundation

/// Tiny offline synthesizer: every sound and the music are generated at launch, so the game
/// ships no audio files and works fully offline.
enum Synth {
    static let sampleRate = 44_100.0

    enum Wave {
        case square(duty: Double)
        case triangle
        case sawtooth
        case sine
        /// Sample-and-hold noise; the frequency controls how often a new value is drawn.
        case noise
    }

    static func samples(_ seconds: Double) -> Int {
        max(1, Int(seconds * sampleRate))
    }

    static func midiToHz(_ note: Int) -> Double {
        440 * pow(2, Double(note - 69) / 12)
    }

    /// One voice with an exponential pitch glide and a linear attack/release envelope,
    /// optionally multiplied by an exponential decay.
    static func tone(_ wave: Wave, from f0: Double, to f1: Double? = nil, duration: Double,
                     volume: Double, attack: Double = 0.004, release: Double = 0.03,
                     decay: Double = 0, vibrato: (depth: Double, rate: Double)? = nil,
                     seed: UInt32 = 0x1234_5678) -> [Float] {
        let n = samples(duration)
        var out = [Float](repeating: 0, count: n)
        let end = f1 ?? f0
        var phase = 0.0
        var noiseState = seed | 1
        var noiseValue = 0.0
        for i in 0..<n {
            let t = Double(i) / sampleRate
            let progress = Double(i) / Double(n)
            var freq = f0 * pow(end / f0, progress)
            if let v = vibrato { freq *= 1 + v.depth * sin(2 * .pi * v.rate * t) }
            let previous = phase
            phase += freq / sampleRate
            phase -= floor(phase)
            let value: Double
            switch wave {
            case .square(let duty): value = phase < duty ? 1 : -1
            case .triangle: value = phase < 0.5 ? phase * 4 - 1 : 3 - phase * 4
            case .sawtooth: value = phase * 2 - 1
            case .sine: value = sin(2 * .pi * phase)
            case .noise:
                if phase < previous || i == 0 {
                    noiseState ^= noiseState << 13
                    noiseState ^= noiseState >> 17
                    noiseState ^= noiseState << 5
                    noiseValue = Double(noiseState % 2000) / 1000 - 1
                }
                value = noiseValue
            }
            var env = 1.0
            if t < attack { env = t / attack }
            let remaining = duration - t
            if remaining < release { env *= max(0, remaining / release) }
            if decay > 0 { env *= exp(-decay * t) }
            out[i] = Float(value * env * volume)
        }
        return out
    }

    static func silence(_ duration: Double) -> [Float] {
        [Float](repeating: 0, count: samples(duration))
    }

    static func concat(_ parts: [[Float]]) -> [Float] {
        parts.flatMap { $0 }
    }

    /// Adds `source` into `target` starting at `offset` samples, growing the target if needed.
    static func mix(_ source: [Float], into target: inout [Float], at offset: Int, gain: Float = 1) {
        let needed = offset + source.count
        if target.count < needed {
            target.append(contentsOf: [Float](repeating: 0, count: needed - target.count))
        }
        for i in 0..<source.count {
            target[offset + i] += source[i] * gain
        }
    }

    static func layered(_ layers: [[Float]]) -> [Float] {
        var out: [Float] = []
        for layer in layers { mix(layer, into: &out, at: 0) }
        return out
    }

    /// A run of notes (MIDI numbers) of equal length.
    static func arpeggio(_ notes: [Int], noteDuration: Double, wave: Wave, volume: Double,
                         release: Double = 0.02) -> [Float] {
        concat(notes.map { tone(wave, from: midiToHz($0), duration: noteDuration, volume: volume, release: release) })
    }

    static func clip(_ samples: [Float]) -> [Float] {
        samples.map { max(-1, min(1, $0)) }
    }

    /// Parses "C5", "F#4", "Bb3" into MIDI numbers.
    static func note(_ name: String) -> Int? {
        let chars = Array(name)
        guard let letter = chars.first else { return nil }
        let base: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]
        guard var semitone = base[letter] else { return nil }
        var index = 1
        if index < chars.count, chars[index] == "#" { semitone += 1; index += 1 }
        else if index < chars.count, chars[index] == "b" { semitone -= 1; index += 1 }
        guard let octave = Int(String(chars[index...])) else { return nil }
        return 12 * (octave + 1) + semitone
    }
}
