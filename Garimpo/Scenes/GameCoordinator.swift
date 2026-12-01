import SpriteKit

/// Owns the long-lived services (audio, ranking, preferences, maps) and switches scenes.
/// Scenes hold only a weak reference back, so a replaced scene is fully released.
@MainActor
final class GameCoordinator: SceneKeyHandling {
    let view: GameView
    let audio: AudioManager
    let highScores: HighScoreTable
    let preferencesStore: PreferencesStore
    let maps: [LevelMap]
    let mapErrors: [MapLoadError]

    private(set) weak var activeScene: (SKScene & SceneKeyHandling)?

    #if DEBUG
    var showsGridInspector = false
    var onSceneUpdate: ((SKScene) -> Void)?
    #endif

    init(view: GameView, defaults: UserDefaults = .standard, bundle: Bundle = .main) {
        self.view = view
        preferencesStore = PreferencesStore(defaults: defaults)
        highScores = HighScoreTable(defaults: defaults)
        audio = AudioManager(preferences: preferencesStore.preferences)
        if let dir = MapLibrary.bundledDirectory(in: bundle) {
            let result = MapLibrary.loadMaps(from: dir)
            maps = result.maps
            mapErrors = result.errors
        } else {
            maps = []
            mapErrors = [MapLoadError(source: MapLibrary.directoryName, line: nil, message: "pasta de mapas ausente no app")]
        }
        for error in mapErrors { NSLog("Garimpo: mapa inválido: %@", error.description) }
        NSLog("Garimpo: %d mapa(s) carregado(s); %@", maps.count, audio.statusMessage)
        view.keyTarget = self
    }

    // MARK: Scenes

    func showTitle(highlightRank: Int? = nil) {
        let scene = TitleScene(coordinator: self, highlightRank: highlightRank)
        present(scene)
        audio.stopMusic()
    }

    func startNewGame(level: Int = 1) {
        guard !maps.isEmpty else { return }
        let seed = UInt64(Date().timeIntervalSince1970 * 1000) & 0xFFFF_FFFF
        let simulation = GameSimulation(maps: maps, startLevel: level, seed: seed)
        let scene = GameScene(coordinator: self, session: GameSession(simulation: simulation))
        present(scene)
    }

    private func present(_ scene: SKScene & SceneKeyHandling) {
        scene.scaleMode = .fill
        activeScene = scene
        view.presentScene(scene)
    }

    // MARK: Preferences

    var preferences: GamePreferences { preferencesStore.preferences }

    func updatePreferences(_ change: (inout GamePreferences) -> Void) {
        var p = preferencesStore.preferences
        change(&p)
        preferencesStore.preferences = p
        audio.preferences = p
    }

    func toggleMute() {
        updatePreferences { $0.isMuted.toggle() }
        if !preferences.isMuted { audio.play(.menuSelect) }
    }

    func toggleMusic() {
        updatePreferences { $0.musicEnabled.toggle() }
    }

    func adjustVolume(_ delta: Double) {
        updatePreferences { $0.adjustMasterVolume(by: delta) }
        audio.play(.menuMove)
    }

    var audioStatusLine: String {
        let p = preferences
        let sound = p.isMuted ? "DESLIGADO" : "LIGADO"
        let music = p.musicEnabled ? "LIGADA" : "DESLIGADA"
        let suffix = audio.isAvailable ? "" : " (SEM AUDIO)"
        return "SOM \(sound)  VOL \(Int((p.masterVolume * 100).rounded()))%  MUSICA \(music)\(suffix)"
    }

    // MARK: SceneKeyHandling (forwarding)

    func handleKeyDown(_ event: KeyEvent) { activeScene?.handleKeyDown(event) }
    func handleKeyUp(_ event: KeyEvent) { activeScene?.handleKeyUp(event) }
    func handleFocusLoss() { activeScene?.handleFocusLoss() }

    /// Debug autopilot runs from a terminal that keeps keyboard focus; it simulates focus
    /// loss itself instead of reacting to the system's.
    var ignoresSystemFocusEvents = false

    /// Window/app focus notifications from AppKit.
    func handleSystemFocusLoss() {
        guard !ignoresSystemFocusEvents else { return }
        handleFocusLoss()
    }

    // MARK: Snapshots (used by the debug autopilot)

    func snapshotPNG() -> Data? {
        guard let scene = view.scene,
              let texture = view.texture(from: scene) else { return nil }
        let image = texture.cgImage()
        let rep = NSBitmapImageRep(cgImage: image)
        return rep.representation(using: .png, properties: [:])
    }
}
