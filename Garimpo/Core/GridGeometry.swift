import CoreGraphics

/// The single place that converts between grid/field coordinates and SpriteKit coordinates.
///
/// - Grid: (col, row), row 0 at the top.
/// - Field pixels: x to the right, y *downwards*, origin at the top-left of the mine (320×176).
/// - Units: field pixels × 16 (see `GridSpec`).
/// - Scene: SpriteKit points, origin at the bottom-left of the 320×200 scene, y upwards.
///   The mine occupies y ∈ [0, 176); the HUD sits above it.
enum GridGeometry {
    static let sceneSize = CGSize(width: 320, height: 200)
    static let fieldOrigin = CGPoint(x: 0, y: 0)
    static let fieldSize = CGSize(width: GridSpec.fieldWidth, height: GridSpec.fieldHeight)
    static var fieldTop: CGFloat { fieldOrigin.y + fieldSize.height }
    static var hudRect: CGRect {
        CGRect(x: 0, y: fieldTop, width: sceneSize.width, height: sceneSize.height - fieldTop)
    }

    static func scenePoint(fieldX x: CGFloat, fieldY y: CGFloat) -> CGPoint {
        CGPoint(x: fieldOrigin.x + x, y: fieldTop - y)
    }

    /// Rounded to whole pixels so sprites stay on the pixel grid.
    static func scenePoint(unitX: Int, unitY: Int) -> CGPoint {
        let px = GridSpec.floorDiv(unitX, GridSpec.unitsPerPixel)
        let py = GridSpec.floorDiv(unitY, GridSpec.unitsPerPixel)
        return scenePoint(fieldX: CGFloat(px), fieldY: CGFloat(py))
    }

    static func scenePoint(center cell: GridPoint) -> CGPoint {
        let c = GridSpec.centerUnits(of: cell)
        return scenePoint(unitX: c.x, unitY: c.y)
    }

    static func scenePoint(of mover: GridMover) -> CGPoint {
        scenePoint(unitX: mover.unitX, unitY: mover.unitY)
    }

    static func fieldPixel(unitX: Int, unitY: Int) -> (x: Int, y: Int) {
        (GridSpec.floorDiv(unitX, GridSpec.unitsPerPixel), GridSpec.floorDiv(unitY, GridSpec.unitsPerPixel))
    }

    /// Where the 320×200 view goes inside a window area: the largest integer scale (in physical
    /// pixels) that fits, centered and pixel aligned; aspect-correct fallback below 1×.
    static func viewportFrame(in bounds: CGRect, backingScale: CGFloat) -> CGRect {
        let base = sceneSize
        let scale = max(backingScale, 1)
        let integerScale = floor(min(bounds.width * scale / base.width, bounds.height * scale / base.height))
        var size: CGSize
        if integerScale >= 1 {
            size = CGSize(width: base.width * integerScale / scale, height: base.height * integerScale / scale)
        } else {
            let fit = min(bounds.width / base.width, bounds.height / base.height)
            size = CGSize(width: base.width * fit, height: base.height * fit)
        }
        size.width = max(size.width, 1)
        size.height = max(size.height, 1)
        let x = ((bounds.width - size.width) / 2 * scale).rounded(.down) / scale
        let y = ((bounds.height - size.height) / 2 * scale).rounded(.down) / scale
        return CGRect(x: bounds.minX + x, y: bounds.minY + y, width: size.width, height: size.height)
    }

    static func cell(atScenePoint p: CGPoint) -> GridPoint? {
        let fx = p.x - fieldOrigin.x
        let fy = fieldTop - p.y
        guard fx >= 0, fy >= 0 else { return nil }
        let cell = GridPoint(Int(fx) / GridSpec.cellPixels, Int(fy) / GridSpec.cellPixels)
        return GridSpec.contains(cell) ? cell : nil
    }
}
