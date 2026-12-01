import Foundation

/// The four cardinal directions. The game has no diagonal movement.
enum Direction: Int, CaseIterable, Codable, CustomStringConvertible {
    case up, down, left, right

    /// Column delta.
    var dx: Int {
        switch self {
        case .left: return -1
        case .right: return 1
        case .up, .down: return 0
        }
    }

    /// Row delta. Rows grow downwards: row 0 is the top of the mine.
    var dy: Int {
        switch self {
        case .up: return -1
        case .down: return 1
        case .left, .right: return 0
        }
    }

    var opposite: Direction {
        switch self {
        case .up: return .down
        case .down: return .up
        case .left: return .right
        case .right: return .left
        }
    }

    var isHorizontal: Bool { self == .left || self == .right }

    var description: String {
        switch self {
        case .up: return "up"
        case .down: return "down"
        case .left: return "left"
        case .right: return "right"
        }
    }
}

/// A cell of the logical grid (column, row). Row 0 is the top row.
struct GridPoint: Hashable, Codable, CustomStringConvertible {
    var col: Int
    var row: Int

    init(_ col: Int, _ row: Int) {
        self.col = col
        self.row = row
    }

    func moved(_ direction: Direction, by steps: Int = 1) -> GridPoint {
        GridPoint(col + direction.dx * steps, row + direction.dy * steps)
    }

    func manhattan(to other: GridPoint) -> Int {
        abs(col - other.col) + abs(row - other.row)
    }

    var description: String { "(\(col),\(row))" }
}

/// Dimensions of the mine and the fixed-point unit system used by every mover.
///
/// Positions are stored in integer *units*: one pixel = 16 units, one cell = 256 units.
/// Integer math keeps the simulation deterministic and easy to test.
enum GridSpec {
    static let cols = 20
    static let rows = 11
    static let cellPixels = 16
    static let unitsPerPixel = 16
    static let unitsPerCell = cellPixels * unitsPerPixel
    static let fieldWidth = cols * cellPixels    // 320 px
    static let fieldHeight = rows * cellPixels   // 176 px
    static let cellCount = cols * rows

    static func contains(_ p: GridPoint) -> Bool {
        p.col >= 0 && p.col < cols && p.row >= 0 && p.row < rows
    }

    static func index(of p: GridPoint) -> Int { p.row * cols + p.col }

    static func point(at index: Int) -> GridPoint { GridPoint(index % cols, index / cols) }

    /// Every cell in reading order (row by row). Used whenever iteration order matters.
    static let allPoints: [GridPoint] = (0..<cellCount).map { GridPoint($0 % cols, $0 / cols) }

    /// Center of a cell in units (x to the right, y downwards).
    static func centerUnits(of p: GridPoint) -> (x: Int, y: Int) {
        (p.col * unitsPerCell + unitsPerCell / 2, p.row * unitsPerCell + unitsPerCell / 2)
    }

    static func cell(containingUnitX x: Int, unitY y: Int) -> GridPoint {
        GridPoint(floorDiv(x, unitsPerCell), floorDiv(y, unitsPerCell))
    }

    static func floorDiv(_ a: Int, _ b: Int) -> Int {
        a >= 0 ? a / b : -((-a + b - 1) / b)
    }
}
