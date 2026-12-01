import XCTest

/// The synthesizer is pure Swift, so the generated sounds can be checked without audio hardware.
final class AudioSynthesisTests: XCTestCase {
    private func stats(_ samples: [Float]) -> (peak: Float, rms: Float) {
        let peak = samples.map { abs($0) }.max() ?? 0
        let rms = (samples.reduce(0) { $0 + $1 * $1 } / Float(max(1, samples.count))).squareRoot()
        return (peak, rms)
    }

    func testEveryEffectIsAudibleAndBounded() {
        for effect in SoundEffect.allCases {
            let samples = effect.render()
            XCTAssertFalse(samples.isEmpty, "\(effect)")
            XCTAssertTrue(samples.allSatisfy(\.isFinite), "\(effect)")
            let s = stats(samples)
            XCTAssertLessThanOrEqual(s.peak, 1.0, "\(effect) clips")
            XCTAssertGreaterThan(s.rms, 0.005, "\(effect) is silent")
            XCTAssertLessThan(Double(samples.count) / Synth.sampleRate, 2.5, "\(effect) too long")
        }
    }

    func testRequiredEffectsExist() {
        let required: [SoundEffect] = [.dig, .emerald(step: 0), .gold, .fire, .reload, .bagFall, .playerDeath,
                                       .huntStart, .extraLife, .shotHit, .bagBreak]
        for effect in required {
            XCTAssertTrue(SoundEffect.allCases.contains(effect), "\(effect)")
        }
    }

    func testMusicLoopsRender() {
        let main = MusicComposer.render(.main)
        let hunt = MusicComposer.render(.hunt)
        XCTAssertEqual(Double(main.count) / Synth.sampleRate, 64 * 60.0 / 138.0 / 2.0, accuracy: 0.05)
        XCTAssertEqual(Double(hunt.count) / Synth.sampleRate, 32 * 60.0 / 172.0 / 2.0, accuracy: 0.05)
        for track in [main, hunt] {
            let s = stats(track)
            XCTAssertLessThanOrEqual(s.peak, 1.0)
            XCTAssertGreaterThan(s.rms, 0.01)
        }
        XCTAssertTrue(MusicComposer.render(.none).isEmpty)
    }

    func testNoteNames() {
        XCTAssertEqual(Synth.note("C4"), 60)
        XCTAssertEqual(Synth.note("A4"), 69)
        XCTAssertEqual(Synth.note("F#4"), 66)
        XCTAssertEqual(Synth.note("Bb3"), 58)
        XCTAssertNil(Synth.note("H2"))
        XCTAssertEqual(Synth.midiToHz(69), 440, accuracy: 0.001)
    }
}

final class ViewportTests: XCTestCase {
    func testIntegerScaleOnRetina() {
        let frame = GridGeometry.viewportFrame(in: CGRect(x: 0, y: 0, width: 960, height: 600), backingScale: 2)
        XCTAssertEqual(frame, CGRect(x: 0, y: 0, width: 960, height: 600))
    }

    func testLetterboxedAndPixelAligned() {
        let frame = GridGeometry.viewportFrame(in: CGRect(x: 0, y: 0, width: 1003, height: 707), backingScale: 2)
        XCTAssertEqual(frame.size, CGSize(width: 960, height: 600), "6 physical pixels per logical pixel")
        XCTAssertEqual((frame.minX * 2).rounded(), frame.minX * 2, "origin on a physical pixel")
        XCTAssertEqual((frame.minY * 2).rounded(), frame.minY * 2)
        XCTAssertEqual(frame.midX, 1003 / 2, accuracy: 0.5)
    }

    func testAspectIsAlwaysPreserved() {
        for (w, h, backing) in [(1440.0, 900.0, 2.0), (1234.0, 456.0, 1.0), (700.0, 1000.0, 2.0), (300.0, 150.0, 1.0)] {
            let frame = GridGeometry.viewportFrame(in: CGRect(x: 0, y: 0, width: w, height: h), backingScale: backing)
            XCTAssertEqual(frame.width / frame.height, 1.6, accuracy: 0.001)
            XCTAssertLessThanOrEqual(frame.width, w + 0.001)
            XCTAssertLessThanOrEqual(frame.height, h + 0.001)
        }
    }

    func testFallsBackBelowOneX() {
        let frame = GridGeometry.viewportFrame(in: CGRect(x: 0, y: 0, width: 300, height: 150), backingScale: 1)
        XCTAssertEqual(frame.size, CGSize(width: 240, height: 150))
    }
}
