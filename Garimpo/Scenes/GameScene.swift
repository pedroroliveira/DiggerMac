import SpriteKit

/// Gameplay scene. It owns no rules: it feeds input to the `GameSession`, then mirrors the
/// simulation state with sprites and turns simulation events into sounds and effects.
@MainActor
final class GameScene: SKScene, SceneKeyHandling {
    enum Mode: Equatable {
        case playing
        case paused
        case gameOver
        case enteringInitials
        case ranking
    }

    weak var coordinator: GameCoordinator?
    let session: GameSession
    var sim: GameSimulation { session.simulation }
    let library = TextureLibrary.shared

    var mode: Mode = .playing
    var lastUpdateTime: TimeInterval?

    // Layers
    let world = SKNode()
    let terrain = TerrainRenderer()
    let itemLayer = SKNode()
    let entityLayer = SKNode()
    let fxLayer = SKNode()
    let hud = HUDNode()
    let overlayLayer = SKNode()

    // Sprites mirrored from the simulation
    var emeraldNodes: [GridPoint: SKSpriteNode] = [:]
    var bagNodes: [Int: SKSpriteNode] = [:]
    var goldNodes: [GridPoint: SKSpriteNode] = [:]
    var monsterNodes: [Int: SKSpriteNode] = [:]
    let playerNode = SKSpriteNode(texture: TextureLibrary.shared.digger[0])
    let projectileNode = SKSpriteNode(texture: TextureLibrary.shared.shot[0])
    let cherryNode = SKSpriteNode(texture: TextureLibrary.shared.cherry)
    var renderedLevelSerial = -1

    // Overlay & game over
    var overlayContent: OverlayContent = .none
    var initials = InitialsEntry()
    var rankingHighlight: Int?
    var finalScore = 0
    var finalLevel = 1

    // Bookkeeping for effects
    var lastDigEffectTick = -100

    #if DEBUG
    var gridInspector: GridInspectorNode?
    var eventCounts: [String: Int] = [:]
    var frameTimes: [Double] = []
    /// CPU time spent in `update(_:)` (simulation + sprite sync), per frame.
    var workTimes: [Double] = []
    #endif

    init(coordinator: GameCoordinator, session: GameSession) {
        self.coordinator = coordinator
        self.session = session
        super.init(size: GridGeometry.sceneSize)
        anchorPoint = .zero
        backgroundColor = .black
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not supported") }

    var audio: AudioManager? { coordinator?.audio }

    override func didMove(to view: SKView) {
        guard world.parent == nil else { return }
        world.addChild(terrain.node)
        terrain.node.zPosition = 0
        itemLayer.zPosition = 10
        entityLayer.zPosition = 20
        fxLayer.zPosition = 30
        world.addChild(itemLayer)
        world.addChild(entityLayer)
        world.addChild(fxLayer)
        addChild(world)
        hud.zPosition = 50
        addChild(hud)
        overlayLayer.zPosition = 100
        overlayLayer.position = CGPoint(x: GridGeometry.sceneSize.width / 2, y: GridGeometry.fieldSize.height / 2)
        addChild(overlayLayer)

        cherryNode.isHidden = true
        itemLayer.addChild(cherryNode)
        projectileNode.isHidden = true
        projectileNode.zPosition = 2
        entityLayer.addChild(projectileNode)
        playerNode.zPosition = 1
        entityLayer.addChild(playerNode)

        #if DEBUG
        if coordinator?.showsGridInspector == true { toggleGridInspector() }
        #endif
        syncWorld()
        refreshOverlay()
    }

    // MARK: - Frame loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastUpdateTime.map { currentTime - $0 } ?? GameSession.tickDuration
        lastUpdateTime = currentTime
        #if DEBUG
        let workStart = ProcessInfo.processInfo.systemUptime
        let measuring = mode == .playing && sim.phase == .playing
        if measuring {
            frameTimes.append(dt)
            if frameTimes.count > 2000 { frameTimes.removeFirst(frameTimes.count - 2000) }
        }
        #endif

        if mode == .playing {
            session.advance(by: dt)
        }
        handleEvents(sim.drainEvents())
        if mode == .playing, sim.phase == .gameOver {
            enterGameOver()
        }
        world.isPaused = mode != .playing
        syncWorld()
        refreshOverlay()
        #if DEBUG
        gridInspector?.update(from: sim)
        if measuring {
            workTimes.append(ProcessInfo.processInfo.systemUptime - workStart)
            if workTimes.count > 2000 { workTimes.removeFirst(workTimes.count - 2000) }
        }
        coordinator?.onSceneUpdate?(self)
        #endif
    }

    // MARK: - Pause & focus

    func pauseGame() {
        guard mode == .playing else { return }
        mode = .paused
        session.pause()
        audio?.pauseMusic()
        audio?.silenceEffects()
        audio?.play(.pause)
        world.isPaused = true
    }

    func resumeGame() {
        guard mode == .paused else { return }
        mode = .playing
        session.resume()
        lastUpdateTime = nil
        audio?.resumeMusic()
        world.isPaused = false
    }

    func handleFocusLoss() {
        session.input.clearAll()
        if mode == .playing {
            pauseGame()
        }
    }

    // MARK: - Game over

    func enterGameOver() {
        finalScore = sim.score.score
        finalLevel = sim.levelNumber
        audio?.stopMusic()
        audio?.play(.gameOver)
        session.input.clearAll()
        if coordinator?.highScores.qualifies(finalScore) == true {
            mode = .enteringInitials
            initials = InitialsEntry()
        } else {
            mode = .gameOver
        }
    }

    func confirmInitials() {
        guard mode == .enteringInitials, let coordinator else { return }
        let entry = HighScoreEntry(initials: initials.text, score: finalScore, level: finalLevel, date: Date())
        rankingHighlight = coordinator.highScores.record(entry)
        coordinator.audio.play(.menuSelect)
        mode = .ranking
    }

    func restartGame() {
        coordinator?.audio.play(.menuSelect)
        coordinator?.startNewGame()
    }

    // MARK: - Keyboard

    func handleKeyDown(_ event: KeyEvent) {
        switch mode {
        case .playing:
            handlePlayingKeyDown(event)
        case .paused:
            if event.isRepeat { return }
            if event.isPause || event.isConfirm {
                resumeGame()
            } else if event.keyCode == KeyCode.q {
                coordinator?.showTitle()
            } else {
                handleAudioKeys(event)
            }
        case .gameOver, .ranking:
            if event.isRepeat { return }
            if event.keyCode == KeyCode.r {
                restartGame()
            } else if event.isConfirm || event.keyCode == KeyCode.escape {
                coordinator?.showTitle(highlightRank: rankingHighlight)
            } else {
                handleAudioKeys(event)
            }
        case .enteringInitials:
            handleInitialsKey(event)
        }
    }

    private func handlePlayingKeyDown(_ event: KeyEvent) {
        if let direction = event.direction {
            session.input.pressDirection(direction, source: Int(event.keyCode))
            return
        }
        if event.isFire {
            session.input.pressFire(source: Int(event.keyCode))
            return
        }
        guard !event.isRepeat else { return }
        if event.isPause {
            pauseGame()
            return
        }
        if handleAudioKeys(event) { return }
        #if DEBUG
        handleDebugKey(event)
        #endif
    }

    @discardableResult
    private func handleAudioKeys(_ event: KeyEvent) -> Bool {
        guard let coordinator else { return false }
        if event.keyCode == KeyCode.m {
            coordinator.toggleMute()
        } else if event.keyCode == KeyCode.t {
            coordinator.toggleMusic()
        } else if event.isVolumeUp {
            coordinator.adjustVolume(GamePreferences.volumeStep)
        } else if event.isVolumeDown {
            coordinator.adjustVolume(-GamePreferences.volumeStep)
        } else {
            return false
        }
        showToast(coordinator.audioStatusLine)
        return true
    }

    private func handleInitialsKey(_ event: KeyEvent) {
        if event.isConfirm, !event.isRepeat {
            confirmInitials()
            return
        }
        switch event.keyCode {
        case KeyCode.left: initials.moveCursor(-1)
        case KeyCode.right: initials.moveCursor(1)
        case KeyCode.up: initials.cycle(1)
        case KeyCode.down: initials.cycle(-1)
        case KeyCode.delete: initials.backspace()
        default:
            guard let ch = event.typedCharacter else { return }
            initials.type(ch)
        }
        audio?.play(.menuMove)
    }

    func handleKeyUp(_ event: KeyEvent) {
        if event.direction != nil {
            session.input.releaseDirection(source: Int(event.keyCode))
        }
        if event.isFire {
            session.input.releaseFire(source: Int(event.keyCode))
        }
    }

    func showToast(_ text: String) {
        fxLayer.childNode(withName: "toast")?.removeFromParent()
        let toast = PixelLabel(text, color: Palette.lightGray, alignment: .center)
        toast.name = "toast"
        toast.position = CGPoint(x: 160, y: 8)
        toast.zPosition = 20
        toast.run(.sequence([.wait(forDuration: 1.5), .fadeOut(withDuration: 0.3), .removeFromParent()]))
        if mode == .playing {
            fxLayer.addChild(toast)
        } else {
            overlayLayer.parent?.childNode(withName: "toast")?.removeFromParent()
            toast.zPosition = 150
            addChild(toast)
        }
    }

    // MARK: - Debug shortcuts (Debug builds only)

    #if DEBUG
    private func handleDebugKey(_ event: KeyEvent) {
        if let n = event.digit, n <= 8 {
            sim.debugLoadLevel(n)
            showToast("DEBUG: MAPA \(n)")
            return
        }
        switch event.keyCode {
        case KeyCode.b:
            sim.debugStartHunt()
            showToast("DEBUG: CACADA")
        case KeyCode.g:
            toggleGridInspector()
        case KeyCode.k:
            sim.debugKillPlayer()
            showToast("DEBUG: PERDEU VIDA")
        case KeyCode.n:
            sim.debugLoadLevel(sim.levelNumber + 1)
            showToast("DEBUG: PROXIMA FASE")
        case KeyCode.i:
            view?.showsFPS.toggle()
            view?.showsNodeCount.toggle()
        default:
            break
        }
    }

    func toggleGridInspector() {
        if let inspector = gridInspector {
            inspector.removeFromParent()
            gridInspector = nil
            coordinator?.showsGridInspector = false
        } else {
            let inspector = GridInspectorNode()
            inspector.zPosition = 40
            world.addChild(inspector)
            gridInspector = inspector
            coordinator?.showsGridInspector = true
        }
    }

    var averageFPS: Double {
        let recent = frameTimes.suffix(600)
        guard !recent.isEmpty else { return 0 }
        return Double(recent.count) / recent.reduce(0, +)
    }

    var worstFrameTime: Double { frameTimes.suffix(600).max() ?? 0 }

    var averageWorkTime: Double {
        let recent = workTimes.suffix(600)
        return recent.isEmpty ? 0 : recent.reduce(0, +) / Double(recent.count)
    }

    var worstWorkTime: Double { workTimes.suffix(600).max() ?? 0 }
    #endif
}

/// Three-letter initials editor for the ranking.
struct InitialsEntry: Equatable {
    static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
    private(set) var letters: [Character] = ["A", "A", "A"]
    private(set) var cursor = 0

    var text: String { String(letters) }

    mutating func type(_ ch: Character) {
        let upper = Character(ch.uppercased())
        guard Self.alphabet.contains(upper) else { return }
        letters[cursor] = upper
        cursor = min(2, cursor + 1)
    }

    mutating func cycle(_ delta: Int) {
        let index = Self.alphabet.firstIndex(of: letters[cursor]) ?? 0
        let count = Self.alphabet.count
        letters[cursor] = Self.alphabet[((index + delta) % count + count) % count]
    }

    mutating func moveCursor(_ delta: Int) {
        cursor = max(0, min(2, cursor + delta))
    }

    mutating func backspace() {
        cursor = max(0, cursor - 1)
    }
}
