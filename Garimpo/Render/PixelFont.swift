import Foundation
import SpriteKit

/// A 5×7 bitmap font so every text is crisp at the 320×200 logical resolution.
/// Lowercase is drawn as uppercase and accents are removed (retro arcade style).
@MainActor
enum PixelFont {
    static let glyphWidth = 5
    static let glyphHeight = 7
    static let advance = 6
    static let lineHeight = 9

    private static let glyphs: [Character: [UInt8]] = [
        "A": [0x0E, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
        "B": [0x1E, 0x11, 0x11, 0x1E, 0x11, 0x11, 0x1E],
        "C": [0x0E, 0x11, 0x10, 0x10, 0x10, 0x11, 0x0E],
        "D": [0x1E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x1E],
        "E": [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x1F],
        "F": [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x10],
        "G": [0x0E, 0x11, 0x10, 0x17, 0x11, 0x11, 0x0F],
        "H": [0x11, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11],
        "I": [0x0E, 0x04, 0x04, 0x04, 0x04, 0x04, 0x0E],
        "J": [0x07, 0x02, 0x02, 0x02, 0x02, 0x12, 0x0C],
        "K": [0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11],
        "L": [0x10, 0x10, 0x10, 0x10, 0x10, 0x10, 0x1F],
        "M": [0x11, 0x1B, 0x15, 0x15, 0x11, 0x11, 0x11],
        "N": [0x11, 0x11, 0x19, 0x15, 0x13, 0x11, 0x11],
        "O": [0x0E, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E],
        "P": [0x1E, 0x11, 0x11, 0x1E, 0x10, 0x10, 0x10],
        "Q": [0x0E, 0x11, 0x11, 0x11, 0x15, 0x12, 0x0D],
        "R": [0x1E, 0x11, 0x11, 0x1E, 0x14, 0x12, 0x11],
        "S": [0x0F, 0x10, 0x10, 0x0E, 0x01, 0x01, 0x1E],
        "T": [0x1F, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
        "U": [0x11, 0x11, 0x11, 0x11, 0x11, 0x11, 0x0E],
        "V": [0x11, 0x11, 0x11, 0x11, 0x11, 0x0A, 0x04],
        "W": [0x11, 0x11, 0x11, 0x15, 0x15, 0x15, 0x0A],
        "X": [0x11, 0x11, 0x0A, 0x04, 0x0A, 0x11, 0x11],
        "Y": [0x11, 0x11, 0x11, 0x0A, 0x04, 0x04, 0x04],
        "Z": [0x1F, 0x01, 0x02, 0x04, 0x08, 0x10, 0x1F],
        "0": [0x0E, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0E],
        "1": [0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E],
        "2": [0x0E, 0x11, 0x01, 0x02, 0x04, 0x08, 0x1F],
        "3": [0x1F, 0x02, 0x04, 0x02, 0x01, 0x11, 0x0E],
        "4": [0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02],
        "5": [0x1F, 0x10, 0x1E, 0x01, 0x01, 0x11, 0x0E],
        "6": [0x06, 0x08, 0x10, 0x1E, 0x11, 0x11, 0x0E],
        "7": [0x1F, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08],
        "8": [0x0E, 0x11, 0x11, 0x0E, 0x11, 0x11, 0x0E],
        "9": [0x0E, 0x11, 0x11, 0x0F, 0x01, 0x02, 0x0C],
        " ": [0, 0, 0, 0, 0, 0, 0],
        ".": [0, 0, 0, 0, 0, 0x0C, 0x0C],
        ",": [0, 0, 0, 0, 0x0C, 0x04, 0x08],
        ":": [0, 0x0C, 0x0C, 0, 0x0C, 0x0C, 0],
        ";": [0, 0x0C, 0x0C, 0, 0x0C, 0x04, 0x08],
        "!": [0x04, 0x04, 0x04, 0x04, 0x04, 0, 0x04],
        "?": [0x0E, 0x11, 0x01, 0x02, 0x04, 0, 0x04],
        "-": [0, 0, 0, 0x1F, 0, 0, 0],
        "+": [0, 0x04, 0x04, 0x1F, 0x04, 0x04, 0],
        "/": [0, 0x01, 0x02, 0x04, 0x08, 0x10, 0],
        "(": [0x02, 0x04, 0x08, 0x08, 0x08, 0x04, 0x02],
        ")": [0x08, 0x04, 0x02, 0x02, 0x02, 0x04, 0x08],
        "'": [0x04, 0x04, 0x08, 0, 0, 0, 0],
        "\"": [0x0A, 0x0A, 0, 0, 0, 0, 0],
        "<": [0x02, 0x04, 0x08, 0x10, 0x08, 0x04, 0x02],
        ">": [0x08, 0x04, 0x02, 0x01, 0x02, 0x04, 0x08],
        "=": [0, 0, 0x1F, 0, 0x1F, 0, 0],
        "%": [0x18, 0x19, 0x02, 0x04, 0x08, 0x13, 0x03],
        "*": [0, 0x04, 0x15, 0x0E, 0x15, 0x04, 0],
        "#": [0x0A, 0x0A, 0x1F, 0x0A, 0x1F, 0x0A, 0x0A],
        "_": [0, 0, 0, 0, 0, 0, 0x1F],
        "$": [0x04, 0x0F, 0x14, 0x0E, 0x05, 0x1E, 0x04],
        "→": [0, 0x04, 0x02, 0x1F, 0x02, 0x04, 0],
        "←": [0, 0x04, 0x08, 0x1F, 0x08, 0x04, 0],
        "↑": [0x04, 0x0E, 0x15, 0x04, 0x04, 0x04, 0],
        "↓": [0, 0x04, 0x04, 0x04, 0x15, 0x0E, 0x04],
        "♪": [0x06, 0x05, 0x04, 0x04, 0x1C, 0x1C, 0],
    ]

    static func normalize(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive], locale: Locale(identifier: "pt_BR")).uppercased()
    }

    static func width(of text: String, scale: Int = 1) -> Int {
        let count = normalize(text).count
        return count == 0 ? 0 : (count * advance - 1) * scale
    }

    /// Renders text into a canvas. A 1-pixel drop shadow (down-right) is added when requested.
    /// The canvas is padded to even dimensions so centered sprites stay pixel aligned.
    static func render(_ text: String, color: UInt32, shadow: UInt32? = Palette.textShadow, scale: Int = 1) -> PixelCanvas {
        let chars = Array(normalize(text))
        let s = max(1, scale)
        let extra = shadow == nil ? 0 : s
        var w = max(1, width(of: text, scale: s) + extra)
        var h = glyphHeight * s + extra
        if w % 2 == 1 { w += 1 }
        if h % 2 == 1 { h += 1 }
        let canvas = PixelCanvas(width: w, height: h)
        func plot(_ color: UInt32, offset: Int) {
            for (i, ch) in chars.enumerated() {
                let bits = glyphs[ch] ?? glyphs["?"]!
                for (row, value) in bits.enumerated() {
                    for col in 0..<glyphWidth where value & (1 << (glyphWidth - 1 - col)) != 0 {
                        canvas.fillRect(x: (i * advance + col) * s + offset, y: row * s + offset,
                                        width: s, height: s, color: color)
                    }
                }
            }
        }
        if let shadow { plot(shadow, offset: s) }
        plot(color, offset: 0)
        return canvas
    }

    /// Big title lettering with a vertical gradient, outline and shadow.
    static func renderTitle(_ text: String, scale: Int, top: UInt32, bottom: UInt32,
                            outline: UInt32, shadow: UInt32) -> PixelCanvas {
        let chars = Array(normalize(text))
        let s = max(1, scale)
        let w = width(of: text, scale: s) + 4
        let h = glyphHeight * s + 4
        let mask = PixelCanvas(width: w, height: h)
        for (i, ch) in chars.enumerated() {
            let bits = glyphs[ch] ?? glyphs["?"]!
            for (row, value) in bits.enumerated() {
                for col in 0..<glyphWidth where value & (1 << (glyphWidth - 1 - col)) != 0 {
                    mask.fillRect(x: (i * advance + col) * s + 1, y: row * s + 1, width: s, height: s, color: Palette.white)
                }
            }
        }
        let out = PixelCanvas(width: w, height: h)
        // shadow
        for y in 0..<h { for x in 0..<w where mask[x, y] != 0 { out[x + 2, y + 2] = shadow } }
        // outline
        for y in 0..<h {
            for x in 0..<w where mask[x, y] != 0 {
                for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)] {
                    out[x + dx, y + dy] = outline
                }
            }
        }
        // gradient fill with a highlight line on the top of each glyph row band
        for y in 0..<h {
            let t = Double(y) / Double(max(1, glyphHeight * s))
            let color = blend(top, bottom, t)
            for x in 0..<w where mask[x, y] != 0 {
                let highlight = mask[x, y - 1] == 0
                out[x, y] = highlight ? blend(color, Palette.white, 0.55) : color
            }
        }
        return out
    }

    static func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
        let t = max(0, min(1, t))
        func ch(_ c: UInt32, _ shift: UInt32) -> Double { Double((c >> shift) & 0xFF) }
        let r = UInt32(ch(a, 16) + (ch(b, 16) - ch(a, 16)) * t)
        let g = UInt32(ch(a, 8) + (ch(b, 8) - ch(a, 8)) * t)
        let bl = UInt32(ch(a, 0) + (ch(b, 0) - ch(a, 0)) * t)
        return 0xFF00_0000 | (r << 16) | (g << 8) | bl
    }

    // MARK: Texture cache

    private static var cache: [String: SKTexture] = [:]

    static func texture(_ text: String, color: UInt32, shadow: UInt32? = Palette.textShadow, scale: Int = 1) -> SKTexture {
        let key = "\(text)|\(color)|\(shadow ?? 0)|\(scale)"
        if let t = cache[key] { return t }
        if cache.count > 600 { cache.removeAll(keepingCapacity: true) }
        let t = render(text, color: color, shadow: shadow, scale: scale).makeTexture()
        cache[key] = t
        return t
    }
}

/// A sprite showing pixel-font text. Re-renders only when the text or color changes.
@MainActor
final class PixelLabel: SKSpriteNode {
    enum Alignment {
        case left, center, right
    }

    var text: String {
        didSet { if text != oldValue { refresh() } }
    }

    var textColor: UInt32 {
        didSet { if textColor != oldValue { refresh() } }
    }

    private let shadowColor: UInt32?
    private let textScale: Int

    init(_ text: String = "", color: UInt32 = Palette.white, shadow: UInt32? = Palette.textShadow,
         scale: Int = 1, alignment: Alignment = .left) {
        self.text = text
        self.textColor = color
        self.shadowColor = shadow
        self.textScale = scale
        super.init(texture: nil, color: .clear, size: CGSize(width: 1, height: 1))
        switch alignment {
        case .left: anchorPoint = CGPoint(x: 0, y: 0.5)
        case .center: anchorPoint = CGPoint(x: 0.5, y: 0.5)
        case .right: anchorPoint = CGPoint(x: 1, y: 0.5)
        }
        refresh()
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func refresh() {
        let t = PixelFont.texture(text, color: textColor, shadow: shadowColor, scale: textScale)
        texture = t
        size = t.size()
    }
}
