import Foundation

/// Drives the simulation with a fixed timestep and owns pause / focus handling.
///
/// The renderer calls `advance(by:)` once per frame with the real elapsed time; the session
/// runs as many 1/60 s ticks as fit. While paused nothing advances, so recharges, monsters,
/// bags, gold timers and the hunt timer all freeze together.
final class GameSession {
    static let tickDuration = 1.0 / Double(Tick.perSecond)
    static let maxFrameDelta = 0.25
    static let maxTicksPerFrame = 8
    /// Frame deltas this close to one tick are snapped to avoid 0/2-tick jitter at 60 Hz.
    static let snapTolerance = 0.002

    let simulation: GameSimulation
    let input: InputState
    private(set) var isPaused = false
    private var accumulator = 0.0

    init(simulation: GameSimulation, input: InputState = InputState()) {
        self.simulation = simulation
        self.input = input
    }

    /// Returns the number of ticks that were run.
    @discardableResult
    func advance(by delta: Double) -> Int {
        guard !isPaused else { return 0 }
        var dt = min(max(delta, 0), Self.maxFrameDelta)
        if abs(dt - Self.tickDuration) < Self.snapTolerance { dt = Self.tickDuration }
        accumulator += dt
        var ticks = 0
        while accumulator + 1e-9 >= Self.tickDuration, ticks < Self.maxTicksPerFrame {
            simulation.step(input.makeTickInput())
            input.endTick()
            accumulator -= Self.tickDuration
            ticks += 1
        }
        if ticks == Self.maxTicksPerFrame { accumulator = 0 }
        return ticks
    }

    func pause() {
        isPaused = true
        accumulator = 0
        input.clearAll()
    }

    func resume() {
        isPaused = false
        accumulator = 0
    }

    /// Window lost focus: pause and forget held keys (their key-up may never arrive).
    func handleFocusLoss() {
        pause()
    }
}
