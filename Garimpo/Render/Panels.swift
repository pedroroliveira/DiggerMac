import SpriteKit

/// Framed message boxes used by every overlay (pause, intro, game over, ranking...).
@MainActor
enum Panels {
    struct Line {
        var text: String
        var color: UInt32 = Palette.white
        var scale: Int = 1

        init(_ text: String, color: UInt32 = Palette.white, scale: Int = 1) {
            self.text = text
            self.color = color
            self.scale = scale
        }
    }

    /// A centered panel listing `lines`. Width adapts to the longest line.
    static func panel(_ lines: [Line], minWidth: Int = 120, padding: Int = 8) -> SKNode {
        let node = SKNode()
        let heights = lines.map { $0.text.isEmpty ? 5 : PixelFont.lineHeight * $0.scale + ($0.scale > 1 ? 2 : 0) }
        let contentWidth = lines.map { PixelFont.width(of: $0.text, scale: $0.scale) + 2 }.max() ?? 0
        var w = max(minWidth, contentWidth + padding * 2)
        var h = heights.reduce(0, +) + padding * 2
        if w % 2 == 1 { w += 1 }
        if h % 2 == 1 { h += 1 }
        let box = frame(width: w, height: h)
        node.addChild(box)

        var y = CGFloat(h) / 2 - CGFloat(padding)
        for (line, lineHeight) in zip(lines, heights) {
            defer { y -= CGFloat(lineHeight) }
            guard !line.text.isEmpty else { continue }
            let label = PixelLabel(line.text, color: line.color, scale: line.scale, alignment: .center)
            label.position = CGPoint(x: 0, y: (y - CGFloat(lineHeight) / 2).rounded())
            node.addChild(label)
        }
        return node
    }

    static func frame(width: Int, height: Int) -> SKSpriteNode {
        let canvas = PixelCanvas(width: width, height: height, fill: Palette.panelFill)
        for x in 0..<width {
            canvas[x, 0] = Palette.panelBorder
            canvas[x, height - 1] = Palette.panelBorder
            canvas[x, 2] = Palette.shade(Palette.panelBorder, 0.45)
            canvas[x, height - 3] = Palette.shade(Palette.panelBorder, 0.45)
        }
        for y in 0..<height {
            canvas[0, y] = Palette.panelBorder
            canvas[width - 1, y] = Palette.panelBorder
        }
        // rivets
        for (x, y) in [(2, 2), (width - 3, 2), (2, height - 3), (width - 3, height - 3)] {
            canvas[x, y] = Palette.gold
        }
        let sprite = SKSpriteNode(texture: canvas.makeTexture())
        sprite.size = CGSize(width: width, height: height)
        return sprite
    }
}
