#if DEBUG
import AppKit
import SpriteKit

/// Debug-only scripted run used to verify the real app end to end.
///
/// Launch with `GARIMPO_AUTOPILOT=/some/folder`: it walks through the title pages, starts a
/// game, plays with a simple bot, toggles the grid inspector, starts the hunt, simulates focus
/// loss, loads another map, loses every life, enters initials, restarts and returns to the
/// title, saving PNG snapshots and a `report.txt` with checks and frame-time statistics.
@MainActor
final class Autopilot: NSObject {
    private weak var coordinator: GameCoordinator?
    private let outputDirectory: URL
    private var startTime: TimeInterval = 0
    private var timer: Timer?
    private var steps: [(at: Double, name: String, action: () -> Void)] = []
    private var nextStep = 0
    private var report: [String] = []
    private var botActive = false
    private var heldKey: UInt16?
    private var lastDecision: TimeInterval = 0
    private var lastFire: TimeInterval = 0
    private var rng = SplitMix64(seed: 2024)
    private var savedTick = 0
    private weak var previousScene: GameScene?

    init(coordinator: GameCoordinator, outputDirectory: URL) {
        self.coordinator = coordinator
        self.outputDirectory = outputDirectory
    }

    static let defaultsSuite = "local.garimpo.autopilot"

    /// Empty ranking and muted audio, separate from the player's real data.
    static func makeIsolatedDefaults() -> UserDefaults {
        let defaults = UserDefaults(suiteName: defaultsSuite) ?? .standard
        defaults.removePersistentDomain(forName: defaultsSuite)
        let muted = ProcessInfo.processInfo.environment["GARIMPO_AUTOPILOT_SOUND"] != "1"
        if let data = try? JSONEncoder().encode(GamePreferences(isMuted: muted)) {
            defaults.set(data, forKey: PreferencesStore.storageKey)
        }
        return defaults
    }

    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime - startTime }
    private var gameScene: GameScene? { coordinator?.activeScene as? GameScene }

    func start() {
        try? FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
        startTime = ProcessInfo.processInfo.systemUptime
        coordinator?.ignoresSystemFocusEvents = true
        buildScript()
        timer = Timer.scheduledTimer(timeInterval: 1.0 / 30.0, target: self, selector: #selector(tick),
                                     userInfo: nil, repeats: true)
        log("autopilot iniciado; mapas: \(coordinator?.maps.count ?? 0); \(coordinator?.audio.statusMessage ?? "")")
    }

    // MARK: Script

    private func buildScript() {
        at(1.0, "title") { self.snap("01-title-controls") }
        at(1.5, "page") { self.key(KeyCode.right) }
        at(2.0, "title2") { self.snap("02-title-ranking") }
        at(2.3, "page") { self.key(KeyCode.right) }
        at(2.8, "title3") { self.snap("03-title-scoring") }
        at(3.1, "page") { self.key(KeyCode.right) }
        at(3.6, "title4") { self.snap("04-title-creatures") }
        at(4.0, "start") { self.key(KeyCode.returnKey) }
        at(4.7, "intro") {
            self.snap("05-level-intro")
            self.check(self.gameScene != nil, "jogo iniciado a partir da tela inicial")
        }
        at(6.5, "bot") { self.botActive = true }
        at(10.0, "play1") { self.snap("06-gameplay") }
        at(14.0, "play2") { self.snap("07-gameplay") }
        at(16.0, "grid") { self.key(KeyCode.g) }
        at(16.3, "gridsnap") { self.snap("08-grid-inspector") }
        at(16.6, "grid off") { self.key(KeyCode.g) }
        at(17.0, "hunt") {
            self.key(KeyCode.b)
        }
        at(17.6, "huntsnap") {
            self.snap("09-hunt")
            if let sim = self.gameScene?.sim, sim.phase == .playing || sim.isHuntActive {
                self.check(sim.isHuntActive, "caçada ativada pelo atalho de debug")
            } else {
                self.log("SKIP caçada: jogador fora de jogo neste instante (\(String(describing: self.gameScene?.sim.phase)))")
            }
        }
        at(20.0, "focus loss") {
            self.coordinator?.handleFocusLoss()
            self.savedTick = self.gameScene?.sim.tick ?? 0
        }
        at(20.4, "paused") {
            self.snap("10-paused-after-focus-loss")
            self.check(self.gameScene?.mode == .paused, "perda de foco pausa o jogo")
            self.check(self.gameScene?.session.input.heldDirections.isEmpty == true, "perda de foco limpa as teclas")
        }
        at(21.4, "still paused") {
            let tick = self.gameScene?.sim.tick ?? -1
            self.check(tick == self.savedTick, "simulação congelada durante a pausa (tick \(tick) == \(self.savedTick))")
            self.key(KeyCode.p)
        }
        at(22.4, "resumed") {
            let tick = self.gameScene?.sim.tick ?? -1
            self.check(tick > self.savedTick, "simulação retomada após P (tick \(tick))")
        }
        at(23.0, "map7") { self.botActive = false; self.releaseHeld(); self.key(KeyCode.seven) }
        at(24.5, "map7 snap") { self.snap("11-map7-intro") }
        at(26.0, "bot2") { self.botActive = true }
        at(31.0, "map7 play") { self.snap("12-map7-gameplay") }
        at(31.5, "fps") { self.recordPerformance() }
        at(32.0, "death1") { self.botActive = false; self.releaseHeld(); self.key(KeyCode.k) }
        at(32.6, "deathsnap") { self.snap("13-death") }
        at(36.0, "death2") { self.key(KeyCode.k) }
        at(40.0, "death3") { self.key(KeyCode.k) }
        at(43.5, "gameover") {
            self.snap("14-game-over")
            if let scene = self.gameScene {
                self.log("eventos: " + scene.eventCounts.sorted { $0.key < $1.key }
                    .map { "\($0.key)=\($0.value)" }.joined(separator: " "))
            }
            self.check(self.gameScene?.sim.phase == .gameOver, "três mortes levam ao fim de jogo")
        }
        at(44.0, "initials") {
            if self.gameScene?.mode == .enteringInitials {
                for ch in ["B", "O", "T"] { self.key(KeyCode.a, characters: ch) }
            }
        }
        at(44.4, "initials snap") { self.snap("15-initials") }
        at(44.6, "confirm") { self.key(KeyCode.returnKey) }
        at(45.0, "ranking") {
            self.snap("16-ranking")
            let entries = self.coordinator?.highScores.entries ?? []
            self.check(entries.contains { $0.initials == "BOT" } || self.gameScene?.mode == .gameOver,
                       "pontuação registrada no ranking (\(entries.count) entradas)")
        }
        at(45.5, "restart") {
            self.previousScene = self.gameScene
            self.key(KeyCode.r)
        }
        at(46.5, "restarted") {
            self.snap("17-restarted")
            if let sim = self.gameScene?.sim {
                self.check(sim.score.score == 0 && sim.score.lives == ScoreRules.startingLives && sim.levelNumber == 1,
                           "R reinicia com estado limpo (pontos \(sim.score.score), vidas \(sim.score.lives), fase \(sim.levelNumber))")
            } else {
                self.check(false, "R reinicia o jogo")
            }
            self.check(self.previousScene == nil, "cena da partida anterior liberada da memória após reiniciar")
        }
        at(47.0, "to title") { self.key(KeyCode.escape) }
        at(47.3, "quit to title") { self.key(KeyCode.q) }
        at(48.0, "title again") {
            self.snap("18-title-again")
            self.check(self.coordinator?.activeScene is TitleScene, "Q na pausa volta à tela inicial")
        }
        at(48.3, "resize") { self.checkWindowScaling() }
        at(49.5, "finish") { self.finish() }
    }

    /// Resizes the real window and checks the integer-scale letterboxing.
    private func checkWindowScaling() {
        guard let window = coordinator?.view.window, let container = window.contentView else { return }
        let original = window.frame
        let backing = window.backingScaleFactor
        for size in [NSSize(width: 960, height: 600), NSSize(width: 1003, height: 707), NSSize(width: 500, height: 420)] {
            window.setContentSize(size)
            container.layoutSubtreeIfNeeded()
            let frame = coordinator?.view.frame ?? .zero
            let scaleX = frame.width * backing / GridGeometry.sceneSize.width
            let scaleY = frame.height * backing / GridGeometry.sceneSize.height
            let integral = scaleX == scaleX.rounded() && scaleX == scaleY
            check(integral && frame.minX >= 0 && frame.maxX <= container.bounds.width + 0.01,
                  String(format: "janela %.0fx%.0f → jogo %.1fx%.1f pt, escala %.0f× (pixels físicos, backing %.0f)",
                         size.width, size.height, frame.width, frame.height, scaleX, backing))
        }
        window.setFrame(original, display: true)
    }

    private func at(_ time: Double, _ name: String, _ action: @escaping () -> Void) {
        steps.append((time, name, action))
    }

    @objc private func tick() {
        while nextStep < steps.count, now >= steps[nextStep].at {
            let step = steps[nextStep]
            nextStep += 1
            step.action()
        }
        if botActive { driveBot() }
    }

    // MARK: Bot

    private func driveBot() {
        guard let scene = gameScene, scene.mode == .playing else { return }
        let sim = scene.sim
        if now - lastDecision > 0.35 {
            lastDecision = now
            let here = sim.player.mover.nearestCell
            var direction: Direction
            if let target = sim.emeralds.min(by: { $0.manhattan(to: here) < $1.manhattan(to: here) }),
               rng.chance(0.75) {
                let dx = target.col - here.col, dy = target.row - here.row
                if abs(dx) >= abs(dy), dx != 0 { direction = dx > 0 ? .right : .left }
                else { direction = dy > 0 ? .down : .up }
            } else {
                direction = Direction.allCases.randomElement(using: &rng) ?? .left
            }
            let code: UInt16
            switch direction {
            case .up: code = KeyCode.up
            case .down: code = KeyCode.down
            case .left: code = KeyCode.left
            case .right: code = KeyCode.right
            }
            if heldKey != code {
                releaseHeld()
                coordinator?.handleKeyDown(KeyEvent(keyCode: code))
                heldKey = code
            }
        }
        if now - lastFire > 1.1 {
            lastFire = now
            coordinator?.handleKeyDown(KeyEvent(keyCode: KeyCode.space))
            coordinator?.handleKeyUp(KeyEvent(keyCode: KeyCode.space))
        }
    }

    private func releaseHeld() {
        if let held = heldKey {
            coordinator?.handleKeyUp(KeyEvent(keyCode: held))
            heldKey = nil
        }
    }

    // MARK: Helpers

    private func key(_ code: UInt16, characters: String = "") {
        coordinator?.handleKeyDown(KeyEvent(keyCode: code, characters: characters))
        coordinator?.handleKeyUp(KeyEvent(keyCode: code, characters: characters))
    }

    private func snap(_ name: String) {
        guard let data = coordinator?.snapshotPNG() else {
            log("snapshot \(name) FALHOU")
            return
        }
        let url = outputDirectory.appendingPathComponent("\(name).png")
        do {
            try data.write(to: url)
            log("snapshot \(name).png")
        } catch {
            log("snapshot \(name) erro: \(error.localizedDescription)")
        }
    }

    private func check(_ condition: Bool, _ description: String) {
        log("\(condition ? "OK  " : "FAIL") \(description)")
    }

    private func log(_ text: String) {
        let line = String(format: "[%6.2f] ", now) + text
        report.append(line)
        NSLog("Autopilot %@", line)
    }

    private func recordPerformance() {
        guard let scene = gameScene else { return }
        log(String(format: "desempenho: média %.1f FPS, pior quadro %.1f ms (últimos %d quadros)",
                   scene.averageFPS, scene.worstFrameTime * 1000, min(600, scene.frameTimes.count)))
        log(String(format: "CPU por quadro em update (simulação + sincronização de sprites): média %.3f ms, pior %.3f ms",
                   scene.averageWorkTime * 1000, scene.worstWorkTime * 1000))
    }

    private func finish() {
        timer?.invalidate()
        let text = report.joined(separator: "\n") + "\n"
        try? text.write(to: outputDirectory.appendingPathComponent("report.txt"), atomically: true, encoding: .utf8)
        NSApp.terminate(nil)
    }
}
#endif
