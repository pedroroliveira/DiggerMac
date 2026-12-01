#if DEBUG
import SpriteKit

/// Debug-only overlay (key G) showing the logical grid: dug cells, open passages,
/// bag reservations, monster targets and the player's cell.
@MainActor
final class GridInspectorNode: SKSpriteNode {
    private let canvas = PixelCanvas(width: GridSpec.fieldWidth, height: GridSpec.fieldHeight)
    private let info = PixelLabel("", color: Palette.cyan, alignment: .left)

    init() {
        super.init(texture: nil, color: .clear, size: GridGeometry.fieldSize)
        anchorPoint = .zero
        position = GridGeometry.fieldOrigin
        info.position = CGPoint(x: 2, y: 6)
        info.zPosition = 1
        addChild(info)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not supported") }

    func update(from sim: GameSimulation) {
        canvas.pixels = Array(repeating: Palette.clear, count: canvas.pixels.count)
        let gridLine = Palette.premultiplied(255, 255, 255, 0.18)
        let dugMark = Palette.premultiplied(80, 160, 255, 0.55)
        let passage: UInt32 = 0xFF40_FF60
        for p in GridSpec.allPoints {
            let x = p.col * 16, y = p.row * 16
            for k in 0..<16 {
                canvas[x + k, y] = gridLine
                canvas[x, y + k] = gridLine
            }
            if sim.terrain.isDug(p) { canvas.fillRect(x: x + 6, y: y + 6, width: 4, height: 4, color: dugMark) }
            if sim.terrain.isOpen(from: p, .right) { canvas.fillRect(x: x + 8, y: y + 7, width: 16, height: 2, color: passage) }
            if sim.terrain.isOpen(from: p, .down) { canvas.fillRect(x: x + 7, y: y + 8, width: 2, height: 16, color: passage) }
        }
        func outline(_ p: GridPoint, _ color: UInt32) {
            let x = p.col * 16, y = p.row * 16
            for k in 0..<16 {
                canvas[x + k, y + 1] = color; canvas[x + k, y + 14] = color
                canvas[x + 1, y + k] = color; canvas[x + 14, y + k] = color
            }
        }
        for bag in sim.bags { bag.mover.occupiedCells.forEach { outline($0, 0xFFFF_3030) } }
        for m in sim.monsters where m.isAlive {
            if let t = m.mover.target { outline(t, 0xFFFF_40FF) }
        }
        for s in sim.map.spawnPoints { outline(s, 0xFFFF_A000) }
        outline(sim.player.mover.nearestCell, 0xFF40_FFFF)
        texture = canvas.makeTexture()
        size = GridGeometry.fieldSize

        let cell = sim.player.mover.nearestCell
        info.text = "P\(cell.col),\(cell.row) M\(sim.aliveMonsterCount)/\(sim.spawnedMonsters)/\(sim.settings.totalMonsters)"
            + " K\(sim.killedMonsters) E\(sim.emeralds.count) T\(sim.levelTick)"
    }
}
#endif
