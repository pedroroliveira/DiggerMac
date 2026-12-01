import SpriteKit

/// Draws the mine (dirt + tunnels) into one 320×176 texture.
///
/// The logical `TerrainGrid` is the source of truth; this renderer only mirrors it:
/// - Every dug cell is a 14×14 black square (1 px inset), every open passage fills the 2 px
///   gap between two squares. That is exactly the walkable area.
/// - While something is moving between two cells, a 14×14 stamp follows it, so a tunnel
///   grows smoothly behind the digger; the cells it is entering are only fully drawn once the
///   move ends, so the black area never runs ahead of the digger.
/// - Dirt next to a tunnel is darkened to give the tunnel a carved edge.
@MainActor
final class TerrainRenderer {
    let node: SKSpriteNode

    private let width = GridSpec.fieldWidth
    private let height = GridSpec.fieldHeight
    private let canvas: PixelCanvas
    /// 0 = dirt, 1 = darkened edge, 2 = tunnel.
    private var state: [UInt8]
    private var dirt: [UInt32]
    private var edgeColor: UInt32 = 0xFF30_1408
    private var renderedDug: [Bool] = []
    private var renderedRight: [Bool] = []
    private var renderedDown: [Bool] = []
    private var dirty = true

    static let tunnelColor = Palette.black
    static let inset = 1

    init() {
        canvas = PixelCanvas(width: GridSpec.fieldWidth, height: GridSpec.fieldHeight)
        state = Array(repeating: 0, count: GridSpec.fieldWidth * GridSpec.fieldHeight)
        dirt = Array(repeating: 0, count: GridSpec.fieldWidth * GridSpec.fieldHeight)
        node = SKSpriteNode(color: .black, size: GridGeometry.fieldSize)
        node.anchorPoint = .zero
        node.position = GridGeometry.fieldOrigin
    }

    /// Redraws everything for a new level.
    func reset(terrain: TerrainGrid, palette index: Int) {
        let palette = SpriteArt.dirtPalettes[((index % SpriteArt.dirtPalettes.count) + SpriteArt.dirtPalettes.count)
                                             % SpriteArt.dirtPalettes.count]
        edgeColor = palette.edge
        for y in 0..<height {
            for x in 0..<width {
                let c = SpriteArt.dirtColor(x: x, y: y, palette: palette)
                dirt[y * width + x] = c
                canvas.pixels[y * width + x] = c
                state[y * width + x] = 0
            }
        }
        renderedDug = Array(repeating: false, count: GridSpec.cellCount)
        renderedRight = renderedDug
        renderedDown = renderedDug
        dirty = true
        update(terrain: terrain, movers: [])
    }

    /// Mirrors the terrain. `movers` are every entity currently travelling between cells.
    func update(terrain: TerrainGrid, movers: [GridMover]) {
        var busyCells = Set<Int>()
        for mover in movers {
            guard mover.isMoving else { continue }
            let p = GameGeometryPixels.center(of: mover)
            carve(x: p.x - 7, y: p.y - 7, w: 14, h: 14)
            for cell in mover.occupiedCells where GridSpec.contains(cell) {
                busyCells.insert(GridSpec.index(of: cell))
            }
        }

        for i in 0..<GridSpec.cellCount {
            let p = GridSpec.point(at: i)
            if terrain.dug[i], !renderedDug[i], !busyCells.contains(i) {
                carve(x: p.col * 16 + Self.inset, y: p.row * 16 + Self.inset, w: 14, h: 14)
                renderedDug[i] = true
            }
            if terrain.openRight[i], !renderedRight[i] {
                let q = GridSpec.index(of: p.moved(.right))
                if !busyCells.contains(i) && !busyCells.contains(q) {
                    carve(x: p.col * 16 + 15, y: p.row * 16 + Self.inset, w: 2, h: 14)
                    renderedRight[i] = true
                }
            }
            if terrain.openDown[i], !renderedDown[i] {
                let q = GridSpec.index(of: p.moved(.down))
                if !busyCells.contains(i) && !busyCells.contains(q) {
                    carve(x: p.col * 16 + Self.inset, y: p.row * 16 + 15, w: 14, h: 2)
                    renderedDown[i] = true
                }
            }
        }

        if dirty {
            node.texture = canvas.makeTexture()
            node.size = GridGeometry.fieldSize
            dirty = false
        }
    }

    private func carve(x: Int, y: Int, w: Int, h: Int) {
        let x0 = max(0, x), y0 = max(0, y)
        let x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            for xx in x0..<x1 {
                let i = yy * width + xx
                if state[i] != 2 {
                    state[i] = 2
                    canvas.pixels[i] = Self.tunnelColor
                    dirty = true
                }
            }
        }
        // Darken the dirt ring around the carved area.
        for yy in max(0, y0 - 1)..<min(height, y1 + 1) {
            for xx in max(0, x0 - 1)..<min(width, x1 + 1) {
                let i = yy * width + xx
                if state[i] == 0 {
                    state[i] = 1
                    canvas.pixels[i] = Palette.blendDark(dirt[i], edgeColor)
                    dirty = true
                }
            }
        }
    }
}

/// Pixel helpers that do not depend on SpriteKit's coordinate system.
enum GameGeometryPixels {
    static func center(of mover: GridMover) -> (x: Int, y: Int) {
        GridGeometry.fieldPixel(unitX: mover.unitX, unitY: mover.unitY)
    }
}

extension Palette {
    /// Mixes a dirt color towards the edge color (used for tunnel borders).
    static func blendDark(_ dirt: UInt32, _ edge: UInt32) -> UInt32 {
        func ch(_ c: UInt32, _ s: UInt32) -> UInt32 { (c >> s) & 0xFF }
        let r = (ch(dirt, 16) + ch(edge, 16) * 2) / 3
        let g = (ch(dirt, 8) + ch(edge, 8) * 2) / 3
        let b = (ch(dirt, 0) + ch(edge, 0) * 2) / 3
        return 0xFF00_0000 | (r << 16) | (g << 8) | b
    }
}
