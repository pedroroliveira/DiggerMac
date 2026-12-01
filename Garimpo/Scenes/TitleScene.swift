import SpriteKit

/// Title screen: logo, rotating pages (controls, ranking, scoring, creatures) and an
/// animated strip of the mine.
@MainActor
final class TitleScene: SKScene, SceneKeyHandling {
    private weak var coordinator: GameCoordinator?
    private let library = TextureLibrary.shared
    private let pageLayer = SKNode()
    private let prompt = PixelLabel("PRESSIONE ENTER PARA JOGAR", color: Palette.gold, alignment: .center)
    private let audioLine = PixelLabel("", color: Palette.gray, alignment: .center)
    private var page = 0
    private var pageTimer: TimeInterval = 0
    private var lastTime: TimeInterval?
    private var blinkTimer: TimeInterval = 0
    private let highlightRank: Int?

    static let pageCount = 4
    static let pageDuration: TimeInterval = 7

    init(coordinator: GameCoordinator, highlightRank: Int?) {
        self.coordinator = coordinator
        self.highlightRank = highlightRank
        super.init(size: GridGeometry.sceneSize)
        anchorPoint = .zero
        backgroundColor = .black
        if highlightRank != nil { page = 1 }
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func didMove(to view: SKView) {
        removeAllChildren()
        buildStatic()
        addChild(pageLayer)
        showPage(page)
    }

    private func buildStatic() {
        let logo = SKSpriteNode(texture: PixelFont.renderTitle("GARIMPO", scale: 3, top: 0xFFFF_F070, bottom: 0xFFE0_7010,
                                                               outline: 0xFF3A_1804, shadow: 0xFF6A_2808).makeTexture())
        logo.position = CGPoint(x: 160, y: 178)
        addChild(logo)
        let gemLeft = SKSpriteNode(texture: library.emerald[0])
        gemLeft.position = CGPoint(x: 80, y: 178)
        let gemRight = SKSpriteNode(texture: library.emerald[0])
        gemRight.position = CGPoint(x: 240, y: 178)
        for gem in [gemLeft, gemRight] {
            gem.run(.repeatForever(.sequence([.wait(forDuration: 1.2), .setTexture(library.emerald[1]),
                                              .wait(forDuration: 0.15), .setTexture(library.emerald[0])])))
            addChild(gem)
        }

        let subtitle = PixelLabel("ESCAVE, COLETE E SOBREVIVA NA MINA", color: Palette.lightGray, alignment: .center)
        subtitle.position = CGPoint(x: 160, y: 158)
        addChild(subtitle)

        prompt.position = CGPoint(x: 160, y: 50)
        addChild(prompt)
        audioLine.position = CGPoint(x: 160, y: 40)
        addChild(audioLine)
        refreshAudioLine()

        if let coordinator, coordinator.maps.isEmpty {
            prompt.text = "NENHUM MAPA VALIDO - VEJA O CONSOLE"
            prompt.textColor = Palette.red
        }

        buildMineStrip()
    }

    private func buildMineStrip() {
        let height = 34
        let palette = SpriteArt.dirtPalettes[0]
        let canvas = PixelCanvas(width: 320, height: height)
        for y in 0..<height {
            for x in 0..<320 { canvas[x, y] = SpriteArt.dirtColor(x: x, y: y, palette: palette) }
        }
        for x in 0..<320 {
            for y in 10..<24 { canvas[x, y] = Palette.black }
            canvas[x, 9] = Palette.blendDark(canvas[x, 9], palette.edge)
            canvas[x, 24] = Palette.blendDark(canvas[x, 24], palette.edge)
        }
        let strip = SKSpriteNode(texture: canvas.makeTexture())
        strip.anchorPoint = .zero
        strip.position = .zero
        addChild(strip)

        for x in stride(from: 24, to: 320, by: 72) {
            let gem = SKSpriteNode(texture: library.emerald[0])
            gem.position = CGPoint(x: x, y: 29)
            gem.setScale(1)
            gem.alpha = 0.9
            addChild(gem)
        }

        // A little chase loop: the monster chases the digger, then the hunt turns the tables.
        let y: CGFloat = 17
        let digger = SKSpriteNode(texture: library.digger[0])
        let monster = SKSpriteNode(texture: library.lurker[0])
        digger.position = CGPoint(x: -20, y: y)
        monster.position = CGPoint(x: -60, y: y)
        addChild(digger)
        addChild(monster)

        let wheel = SKAction.repeatForever(.animate(with: library.digger, timePerFrame: 0.1))
        digger.run(wheel)
        let chaseTextures = SKAction.repeatForever(.animate(with: library.lurker, timePerFrame: 0.15))
        let fleeTextures = SKAction.repeatForever(.animate(with: library.scared, timePerFrame: 0.12))

        let runRight = SKAction.moveTo(x: 360, duration: 6)
        let runLeft = SKAction.moveTo(x: -60, duration: 6)
        digger.run(.repeatForever(.sequence([
            .scaleX(to: 1, duration: 0), .moveTo(x: -20, duration: 0), runRight,
            .scaleX(to: -1, duration: 0), .moveTo(x: 380, duration: 0), .wait(forDuration: 0.3),
            .moveTo(x: -40, duration: 6), .wait(forDuration: 0.3),
        ])))
        monster.run(.repeatForever(.sequence([
            .run { [weak monster] in monster?.removeAction(forKey: "anim"); monster?.run(chaseTextures, withKey: "anim") },
            .moveTo(x: -60, duration: 0), runRight, .wait(forDuration: 0.3),
            .run { [weak monster] in monster?.removeAction(forKey: "anim"); monster?.run(fleeTextures, withKey: "anim") },
            .moveTo(x: 340, duration: 0), runLeft, .wait(forDuration: 0.3),
        ])))
    }

    private func refreshAudioLine() {
        audioLine.text = coordinator?.audioStatusLine ?? ""
    }

    // MARK: Pages

    private func showPage(_ index: Int) {
        page = (index % Self.pageCount + Self.pageCount) % Self.pageCount
        pageTimer = 0
        pageLayer.removeAllChildren()
        switch page {
        case 0: buildControlsPage()
        case 1: buildRankingPage()
        case 2: buildScoringPage()
        default: buildCreaturesPage()
        }
        let dots = PixelLabel((0..<Self.pageCount).map { $0 == page ? "*" : "." }.joined(separator: " ")
                              + "   ← →", color: Palette.darkGray, alignment: .center)
        dots.position = CGPoint(x: 160, y: 62)
        pageLayer.addChild(dots)
    }

    private func pageTitle(_ text: String) {
        let title = PixelLabel(text, color: Palette.amber, alignment: .center)
        title.position = CGPoint(x: 160, y: 142)
        pageLayer.addChild(title)
    }

    private func row(_ y: CGFloat, key: String, action: String, keyColor: UInt32 = Palette.gold) {
        let k = PixelLabel(key, color: keyColor, alignment: .right)
        k.position = CGPoint(x: 150, y: y)
        let a = PixelLabel(action, color: Palette.white)
        a.position = CGPoint(x: 162, y: y)
        pageLayer.addChild(k)
        pageLayer.addChild(a)
    }

    private func buildControlsPage() {
        pageTitle("CONTROLES")
        let rows: [(String, String)] = [
            ("SETAS / WASD", "MOVER E CAVAR"),
            ("ESPACO / F1", "ATIRAR"),
            ("ENTER", "INICIAR / CONFIRMAR"),
            ("P / ESC", "PAUSAR"),
            ("R", "REINICIAR NO FIM"),
            ("M", "LIGAR/DESLIGAR SOM"),
            ("+ / -   T", "VOLUME   MUSICA"),
        ]
        for (i, r) in rows.enumerated() {
            row(130 - CGFloat(i) * 9, key: r.0, action: r.1)
        }
    }

    private func buildRankingPage() {
        pageTitle("RANKING")
        guard let entries = coordinator?.highScores.entries else { return }
        for i in 0..<HighScoreTable.capacity {
            let column = i / 5
            let line = i % 5
            let x: CGFloat = column == 0 ? 34 : 178
            let y = 128 - CGFloat(line) * 12
            let text: String
            if i < entries.count {
                let e = entries[i]
                text = String(format: "%2d %@ %06d F%02d", i + 1, e.initials, min(e.score, 999_999), min(e.level, 99))
            } else {
                text = String(format: "%2d --- ------ ---", i + 1)
            }
            let highlighted = i == highlightRank
            let label = PixelLabel(text, color: highlighted ? Palette.green : (i < 3 ? Palette.gold : Palette.white))
            label.position = CGPoint(x: x, y: y)
            if highlighted {
                label.run(.repeatForever(.sequence([.fadeAlpha(to: 0.3, duration: 0.3), .fadeAlpha(to: 1, duration: 0.3)])))
            }
            pageLayer.addChild(label)
        }
    }

    private func buildScoringPage() {
        pageTitle("PONTUACAO")
        let items: [(SKTexture?, String)] = [
            (library.emerald[0], "ESMERALDA ............ 25"),
            (nil, "8 ESMERALDAS SEGUIDAS . +250"),
            (library.gold[0], "OURO ................ 500"),
            (library.lurker[0], "MONSTRO (TIRO/SACO) .. 250"),
            (library.cherry, "CEREJAS ............. 1000"),
            (library.scared[0], "CACADA: 200 400 800 1600.."),
            (library.lifeIcon, "VIDA EXTRA A CADA 20000"),
        ]
        for (i, item) in items.enumerated() {
            let y = 131 - CGFloat(i) * 10
            if let texture = item.0 {
                let icon = SKSpriteNode(texture: texture)
                icon.setScale(texture.size().width > 12 ? 0.5 : 1)
                icon.position = CGPoint(x: 70, y: y)
                pageLayer.addChild(icon)
            }
            let label = PixelLabel(item.1, color: Palette.white)
            label.position = CGPoint(x: 84, y: y)
            pageLayer.addChild(label)
        }
    }

    private func buildCreaturesPage() {
        pageTitle("HABITANTES DA MINA")
        let entries: [(SKTexture, String, String)] = [
            (library.lurker[0], "ESPREITADOR", "SEGUE VOCE PELOS TUNEIS"),
            (library.gnawer[0], "ROEDOR", "CAVA O PROPRIO CAMINHO"),
            (library.bag, "SACO DE OURO", "CAI E ESMAGA. QUEDA LONGA = OURO"),
            (library.cherry, "CEREJAS", "SURGEM QUANDO TODOS ENTRAM"),
        ]
        for (i, e) in entries.enumerated() {
            let y = 132 - CGFloat(i) * 17
            let icon = SKSpriteNode(texture: e.0)
            icon.position = CGPoint(x: 40, y: y - 3)
            pageLayer.addChild(icon)
            let name = PixelLabel(e.1, color: Palette.gold)
            name.position = CGPoint(x: 56, y: y)
            let info = PixelLabel(e.2, color: Palette.lightGray)
            info.position = CGPoint(x: 56, y: y - 8)
            pageLayer.addChild(name)
            pageLayer.addChild(info)
        }
    }

    // MARK: Loop

    override func update(_ currentTime: TimeInterval) {
        let dt = lastTime.map { min(0.25, currentTime - $0) } ?? 0
        lastTime = currentTime
        pageTimer += dt
        blinkTimer += dt
        if pageTimer >= Self.pageDuration { showPage(page + 1) }
        prompt.isHidden = Int(blinkTimer * 2.5) % 3 == 2
        #if DEBUG
        coordinator?.onSceneUpdate?(self)
        #endif
    }

    // MARK: Keys

    func handleKeyDown(_ event: KeyEvent) {
        guard let coordinator else { return }
        if event.isConfirm, !event.isRepeat {
            guard !coordinator.maps.isEmpty else { return }
            coordinator.audio.play(.menuSelect)
            coordinator.startNewGame()
            return
        }
        switch event.keyCode {
        case KeyCode.m where !event.isRepeat:
            coordinator.toggleMute()
        case KeyCode.t where !event.isRepeat:
            coordinator.toggleMusic()
        case KeyCode.left:
            coordinator.audio.play(.menuMove)
            showPage(page - 1)
        case KeyCode.right:
            coordinator.audio.play(.menuMove)
            showPage(page + 1)
        default:
            if event.isVolumeUp { coordinator.adjustVolume(GamePreferences.volumeStep) }
            if event.isVolumeDown { coordinator.adjustVolume(-GamePreferences.volumeStep) }
            #if DEBUG
            if let n = event.digit, !event.isRepeat, !coordinator.maps.isEmpty {
                coordinator.startNewGame(level: n)
                return
            }
            #endif
        }
        refreshAudioLine()
    }

    func handleKeyUp(_ event: KeyEvent) {}

    func handleFocusLoss() {}
}
