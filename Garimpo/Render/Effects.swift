import SpriteKit

/// Short-lived cosmetic effects. They run as SKActions inside the world layer, which is paused
/// together with the game, and remove themselves when done.
@MainActor
enum Effects {
    private static var library: TextureLibrary { TextureLibrary.shared }

    static func explosion(at point: CGPoint) -> SKNode {
        let node = SKSpriteNode(texture: library.explosion[0])
        node.position = point
        node.run(.sequence([.animate(with: library.explosion, timePerFrame: 0.05), .removeFromParent()]))
        return node
    }

    static func sparkle(at point: CGPoint, textures: [SKTexture], delay: TimeInterval = 0) -> SKNode {
        let node = SKSpriteNode(texture: textures[0])
        node.position = point
        node.alpha = delay > 0 ? 0 : 1
        node.run(.sequence([.wait(forDuration: delay), .fadeIn(withDuration: 0),
                            .animate(with: textures, timePerFrame: 0.06), .removeFromParent()]))
        return node
    }

    static func popup(_ text: String, at point: CGPoint, color: UInt32 = Palette.gold) -> SKNode {
        let label = PixelLabel(text, color: color, alignment: .center)
        label.position = CGPoint(x: point.x.rounded(), y: (point.y + 8).rounded())
        label.zPosition = 5
        let rise = SKAction.customAction(withDuration: 0.9) { node, elapsed in
            node.position.y = (point.y + 8 + CGFloat(Int(elapsed * 14))).rounded()
        }
        label.run(.sequence([rise, .fadeOut(withDuration: 0.25), .removeFromParent()]))
        return label
    }

    /// Small debris squares that fly away from `point` (digging, bag bursts).
    static func debris(at point: CGPoint, colors: [UInt32], count: Int, spread: CGFloat,
                       towards direction: Direction?, seed: Int) -> SKNode {
        let container = SKNode()
        container.position = point
        var rng = SplitMix64(seed: UInt64(truncatingIfNeeded: seed &* 2_654_435_761 &+ 97))
        for i in 0..<count {
            let size = CGFloat(Int.random(in: 1...2, using: &rng))
            let bit = library.block(color: colors[i % colors.count], size: CGSize(width: size, height: size))
            var dx = CGFloat.random(in: -spread...spread, using: &rng)
            var dy = CGFloat.random(in: 0...spread, using: &rng)
            if let d = direction {
                // Throw the dirt backwards, away from the drill.
                dx += CGFloat(-d.dx) * spread
                dy += CGFloat(d.dy) * spread
            }
            let duration = Double.random(in: 0.18...0.35, using: &rng)
            bit.run(.sequence([.group([.moveBy(x: dx.rounded(), y: dy.rounded(), duration: duration),
                                       .fadeOut(withDuration: duration)]),
                               .removeFromParent()]))
            container.addChild(bit)
        }
        container.run(.sequence([.wait(forDuration: 0.4), .removeFromParent()]))
        return container
    }

    static func coins(at point: CGPoint, seed: Int) -> SKNode {
        let container = SKNode()
        container.position = point
        var rng = SplitMix64(seed: UInt64(truncatingIfNeeded: seed &+ 17))
        for _ in 0..<8 {
            let coin = library.block(color: Bool.random(using: &rng) ? Palette.gold : 0xFFFF_F090,
                                     size: CGSize(width: 2, height: 2))
            let dx = CGFloat(Int.random(in: -10...10, using: &rng))
            let up = CGFloat(Int.random(in: 6...14, using: &rng))
            let jump = SKAction.sequence([.moveBy(x: dx / 2, y: up, duration: 0.15),
                                          .moveBy(x: dx / 2, y: -up - 4, duration: 0.2)])
            coin.run(.sequence([jump, .fadeOut(withDuration: 0.1), .removeFromParent()]))
            container.addChild(coin)
        }
        container.run(.sequence([.wait(forDuration: 0.6), .removeFromParent()]))
        return container
    }

    /// One-pixel screen shake on a node.
    static func shake(_ node: SKNode, strength: CGFloat = 1, times: Int = 4) -> SKAction {
        var steps: [SKAction] = []
        for i in 0..<times {
            let dir: CGFloat = i % 2 == 0 ? 1 : -1
            steps.append(.moveTo(y: dir * strength, duration: 0.03))
        }
        steps.append(.moveTo(y: 0, duration: 0.03))
        return .sequence(steps)
    }

    static func flash(size: CGSize, color: UInt32) -> SKNode {
        let node = library.block(color: color, size: size)
        node.anchorPoint = .zero
        node.alpha = 0.55
        node.run(.sequence([.fadeOut(withDuration: 0.35), .removeFromParent()]))
        return node
    }
}
