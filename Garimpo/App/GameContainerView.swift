import AppKit
import SpriteKit

/// Black window content that keeps the 320×200 game at an integer scale (in physical pixels),
/// centered with letterboxing. See `GridGeometry.viewportFrame(in:backingScale:)`.
@MainActor
final class GameContainerView: NSView {
    let gameView: GameView

    init(gameView: GameView) {
        self.gameView = gameView
        super.init(frame: NSRect(x: 0, y: 0, width: 960, height: 600))
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        addSubview(gameView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isOpaque: Bool { true }

    override func layout() {
        super.layout()
        gameView.frame = GridGeometry.viewportFrame(in: bounds, backingScale: window?.backingScaleFactor ?? 2)
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        needsLayout = true
    }
}
