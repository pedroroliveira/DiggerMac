import SpriteKit

/// Compact two-row HUD above the mine: score, record, level, lives, shot charge, hunt timer.
@MainActor
final class HUDNode: SKNode {
    struct Snapshot: Equatable {
        var score: Int
        var record: Int
        var level: Int
        var lives: Int
        var weaponReady: Bool
        var weaponCharge: Double
        var huntFraction: Double?
        var huntWarning: Bool
        var muted: Bool
        var tick: Int
    }

    private let library = TextureLibrary.shared
    private let scoreTitle = PixelLabel("PONTOS", color: Palette.gold)
    private let scoreValue = PixelLabel("000000", color: Palette.white)
    private let recordTitle = PixelLabel("RECORDE", color: Palette.gold)
    private let recordValue = PixelLabel("000000", color: Palette.white)
    private let levelLabel = PixelLabel("FASE 01", color: Palette.gold, alignment: .right)
    private var lifeIcons: [SKSpriteNode] = []
    private let livesCount = PixelLabel("", color: Palette.white)
    private let weaponIcon: SKSpriteNode
    private let weaponBack: SKSpriteNode
    private let weaponFill: SKSpriteNode
    private let weaponText = PixelLabel("TIRO", color: Palette.gray)
    private let huntLabel = PixelLabel("CACADA", color: Palette.cyan)
    private let huntBack: SKSpriteNode
    private let huntFill: SKSpriteNode
    private let muteLabel = PixelLabel("SOM OFF", color: Palette.gray, alignment: .right)
    private var last: Snapshot?

    static let maxLifeIcons = 6
    private let row1: CGFloat
    private let row2: CGFloat

    override init() {
        let hud = GridGeometry.hudRect
        row1 = hud.minY + 17
        row2 = hud.minY + 7
        weaponIcon = SKSpriteNode(texture: TextureLibrary.shared.shot[0])
        weaponBack = TextureLibrary.shared.block(color: 0xFF30_2010, size: CGSize(width: 32, height: 4))
        weaponFill = TextureLibrary.shared.block(color: Palette.amber, size: CGSize(width: 32, height: 4))
        huntBack = TextureLibrary.shared.block(color: 0xFF10_2030, size: CGSize(width: 64, height: 4))
        huntFill = TextureLibrary.shared.block(color: Palette.cyan, size: CGSize(width: 64, height: 4))
        super.init()

        let background = library.block(color: Palette.hudBackground, size: hud.size)
        background.anchorPoint = .zero
        background.position = hud.origin
        addChild(background)
        let line = library.block(color: Palette.hudLine, size: CGSize(width: hud.width, height: 1))
        line.anchorPoint = .zero
        line.position = CGPoint(x: 0, y: hud.minY)
        addChild(line)

        scoreTitle.position = CGPoint(x: 4, y: row1)
        scoreValue.position = CGPoint(x: 44, y: row1)
        recordTitle.position = CGPoint(x: 112, y: row1)
        recordValue.position = CGPoint(x: 158, y: row1)
        levelLabel.position = CGPoint(x: 316, y: row1)
        [scoreTitle, scoreValue, recordTitle, recordValue, levelLabel].forEach(addChild)

        for i in 0..<Self.maxLifeIcons {
            let icon = SKSpriteNode(texture: library.lifeIcon)
            icon.anchorPoint = CGPoint(x: 0, y: 0.5)
            icon.position = CGPoint(x: 4 + CGFloat(i) * 14, y: row2)
            addChild(icon)
            lifeIcons.append(icon)
        }
        livesCount.position = CGPoint(x: 20, y: row2)
        addChild(livesCount)

        weaponText.position = CGPoint(x: 96, y: row2)
        weaponIcon.position = CGPoint(x: 126, y: row2)
        weaponBack.anchorPoint = CGPoint(x: 0, y: 0.5)
        weaponBack.position = CGPoint(x: 132, y: row2)
        weaponFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        weaponFill.position = CGPoint(x: 132, y: row2)
        [weaponText, weaponIcon, weaponBack, weaponFill].forEach(addChild)

        huntLabel.position = CGPoint(x: 182, y: row2)
        huntBack.anchorPoint = CGPoint(x: 0, y: 0.5)
        huntBack.position = CGPoint(x: 222, y: row2)
        huntFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        huntFill.position = CGPoint(x: 222, y: row2)
        [huntLabel, huntBack, huntFill].forEach(addChild)

        muteLabel.position = CGPoint(x: 316, y: row2)
        addChild(muteLabel)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(_ s: Snapshot) {
        guard s != last else { return }
        defer { last = s }

        scoreValue.text = String(format: "%06d", min(s.score, 999_999))
        recordValue.text = String(format: "%06d", min(max(s.record, s.score), 999_999))
        levelLabel.text = String(format: "FASE %02d", s.level)

        let shownIcons = s.lives <= Self.maxLifeIcons ? s.lives : 1
        for (i, icon) in lifeIcons.enumerated() { icon.isHidden = i >= shownIcons }
        livesCount.isHidden = s.lives <= Self.maxLifeIcons
        livesCount.text = "X\(s.lives)"

        let blink = (s.tick / 15) % 2 == 0
        weaponFill.xScale = CGFloat(max(0, min(1, s.weaponCharge)))
        weaponFill.color = Palette.color(s.weaponReady ? (blink ? Palette.gold : Palette.amber) : 0xFF90_6030)
        weaponIcon.texture = library.shot[s.weaponReady && !blink ? 1 : 0]
        weaponIcon.alpha = s.weaponReady ? 1 : 0.35
        weaponText.textColor = s.weaponReady ? Palette.gold : Palette.gray

        let huntOn = s.huntFraction != nil
        huntLabel.isHidden = !huntOn
        huntBack.isHidden = !huntOn
        huntFill.isHidden = !huntOn
        if let fraction = s.huntFraction {
            huntFill.xScale = CGFloat(max(0, min(1, fraction)))
            let warnBlink = (s.tick / 6) % 2 == 0
            let color = s.huntWarning ? (warnBlink ? Palette.red : Palette.white) : Palette.cyan
            huntFill.color = Palette.color(color)
            huntLabel.textColor = s.huntWarning ? color : Palette.cyan
        }
        muteLabel.isHidden = !s.muted || huntOn
    }
}
