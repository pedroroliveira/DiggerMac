import CoreGraphics
import SpriteKit

/// Colors are 32-bit ARGB literals (0xAARRGGBB), premultiplied when partially transparent.
enum Palette {
    static let clear: UInt32 = 0x0000_0000
    static let black: UInt32 = 0xFF00_0000
    static let white: UInt32 = 0xFFFF_FFFF
    static let textShadow: UInt32 = 0xFF24_1006
    static let gold: UInt32 = 0xFFFF_D040
    static let amber: UInt32 = 0xFFFF_A030
    static let orange: UInt32 = 0xFFFF_8020
    static let red: UInt32 = 0xFFF0_4030
    static let green: UInt32 = 0xFF50_E878
    static let cyan: UInt32 = 0xFF70_D8F8
    static let lightGray: UInt32 = 0xFFC0_C0C8
    static let gray: UInt32 = 0xFF80_8088
    static let darkGray: UInt32 = 0xFF40_4048
    static let hudBackground: UInt32 = 0xFF0C_0604
    static let hudLine: UInt32 = 0xFF8C_5A20
    static let panelFill: UInt32 = premultiplied(0x14, 0x0A, 0x04, 0.92)
    static let panelBorder: UInt32 = 0xFFC8_8C30

    static func premultiplied(_ r: Int, _ g: Int, _ b: Int, _ alpha: Double) -> UInt32 {
        let a = max(0, min(1, alpha))
        let pr = UInt32(Double(r) * a), pg = UInt32(Double(g) * a), pb = UInt32(Double(b) * a)
        return (UInt32(a * 255) << 24) | (pr << 16) | (pg << 8) | pb
    }

    static func color(_ argb: UInt32) -> SKColor {
        let a = CGFloat((argb >> 24) & 0xFF) / 255
        let r = CGFloat((argb >> 16) & 0xFF) / 255
        let g = CGFloat((argb >> 8) & 0xFF) / 255
        let b = CGFloat(argb & 0xFF) / 255
        guard a > 0 else { return SKColor(red: 0, green: 0, blue: 0, alpha: 0) }
        return SKColor(red: r / a, green: g / a, blue: b / a, alpha: a)
    }

    /// Darkens an opaque color by `factor` (0...1).
    static func shade(_ argb: UInt32, _ factor: Double) -> UInt32 {
        let r = Double((argb >> 16) & 0xFF) * factor
        let g = Double((argb >> 8) & 0xFF) * factor
        let b = Double(argb & 0xFF) * factor
        return (argb & 0xFF00_0000) | (UInt32(r) << 16) | (UInt32(g) << 8) | UInt32(b)
    }
}

/// A small CPU pixel buffer (top-left origin) that becomes a nearest-filtered texture.
final class PixelCanvas {
    let width: Int
    let height: Int
    var pixels: [UInt32]

    init(width: Int, height: Int, fill: UInt32 = Palette.clear) {
        self.width = max(1, width)
        self.height = max(1, height)
        pixels = Array(repeating: fill, count: self.width * self.height)
    }

    subscript(x: Int, y: Int) -> UInt32 {
        get {
            guard x >= 0, y >= 0, x < width, y < height else { return Palette.clear }
            return pixels[y * width + x]
        }
        set {
            guard x >= 0, y >= 0, x < width, y < height else { return }
            pixels[y * width + x] = newValue
        }
    }

    func fillRect(x: Int, y: Int, width w: Int, height h: Int, color: UInt32) {
        let x0 = max(0, x), y0 = max(0, y)
        let x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            let row = yy * width
            for xx in x0..<x1 { pixels[row + xx] = color }
        }
    }

    /// Copies the opaque pixels of `other` at (x, y).
    func draw(_ other: PixelCanvas, x: Int, y: Int) {
        for yy in 0..<other.height {
            for xx in 0..<other.width {
                let c = other.pixels[yy * other.width + xx]
                if c >> 24 != 0 { self[x + xx, y + yy] = c }
            }
        }
    }

    func makeImage() -> CGImage? {
        let bitmapInfo = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue
                                      | CGBitmapInfo.byteOrder32Little.rawValue)
        let data = pixels.withUnsafeBytes { Data($0) }
        guard let provider = CGDataProvider(data: data as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: space, bitmapInfo: bitmapInfo,
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    func makeTexture() -> SKTexture {
        guard let image = makeImage() else {
            return SKTexture()
        }
        let texture = SKTexture(cgImage: image)
        texture.filteringMode = .nearest
        return texture
    }
}

/// Pixel art written as rows of characters; each character maps to a color in `palette`.
/// Characters missing from the palette (usually ".") are transparent.
struct PixelArt {
    let rows: [String]
    let palette: [Character: UInt32]

    init(_ rows: [String], palette: [Character: UInt32]) {
        assert(!rows.isEmpty && Set(rows.map(\.count)).count == 1, "pixel art rows must have equal length")
        self.rows = rows
        self.palette = palette
    }

    var width: Int { rows.first?.count ?? 0 }
    var height: Int { rows.count }

    func canvas() -> PixelCanvas {
        let c = PixelCanvas(width: width, height: height)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() {
                if let color = palette[ch] { c[x, y] = color }
            }
        }
        return c
    }

    func recolored(_ changes: [Character: UInt32]) -> PixelArt {
        PixelArt(rows, palette: palette.merging(changes) { $1 })
    }

    func replacingRows(_ replacements: [Int: String]) -> PixelArt {
        var newRows = rows
        for (index, row) in replacements { newRows[index] = row }
        return PixelArt(newRows, palette: palette)
    }

    /// Same shape, every opaque pixel painted with one color.
    func silhouette(_ color: UInt32) -> PixelArt {
        var map: [Character: UInt32] = [:]
        for key in palette.keys { map[key] = color }
        return PixelArt(rows, palette: map)
    }
}
