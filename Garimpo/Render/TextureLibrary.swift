import SpriteKit

/// All game textures, generated once from the pixel art at launch (nothing is downloaded).
@MainActor
final class TextureLibrary {
    static let shared = TextureLibrary()

    let digger: [SKTexture]
    let diggerFlash: SKTexture
    let lifeIcon: SKTexture
    let lurker: [SKTexture]
    let gnawer: [SKTexture]
    let scared: [SKTexture]
    let scaredFlash: [SKTexture]
    let lurkerSplat: SKTexture
    let gnawerSplat: SKTexture
    let lurkerGhost: SKTexture
    let bag: SKTexture
    let gold: [SKTexture]
    let emerald: [SKTexture]
    let cherry: SKTexture
    let shot: [SKTexture]
    let explosion: [SKTexture]
    let sparkleGreen: [SKTexture]
    let sparkleGold: [SKTexture]
    let sparkleWhite: [SKTexture]
    let smoke: [SKTexture]
    let pixel: SKTexture

    private init() {
        func tex(_ art: PixelArt) -> SKTexture { art.canvas().makeTexture() }
        digger = [tex(SpriteArt.digger0), tex(SpriteArt.digger1)]
        diggerFlash = tex(SpriteArt.digger0.silhouette(Palette.white))
        lifeIcon = tex(SpriteArt.lifeIcon)
        lurker = [tex(SpriteArt.lurker0), tex(SpriteArt.lurker1)]
        gnawer = [tex(SpriteArt.gnawer0), tex(SpriteArt.gnawer1)]
        scared = [tex(SpriteArt.scared0), tex(SpriteArt.scared1)]
        scaredFlash = [tex(SpriteArt.scared0.recolored(SpriteArt.scaredFlashChanges)),
                       tex(SpriteArt.scared1.recolored(SpriteArt.scaredFlashChanges))]
        lurkerSplat = tex(SpriteArt.splat)
        gnawerSplat = tex(SpriteArt.splat.recolored(["m": SpriteArt.gnawerPalette["m"]!, "K": SpriteArt.gnawerPalette["K"]!]))
        lurkerGhost = tex(SpriteArt.lurker0.silhouette(0xFFE8_D8FF))
        bag = tex(SpriteArt.bag)
        gold = [tex(SpriteArt.gold0), tex(SpriteArt.gold1)]
        emerald = [tex(SpriteArt.emerald0), tex(SpriteArt.emerald1)]
        cherry = tex(SpriteArt.cherry)
        shot = [tex(SpriteArt.shot0), tex(SpriteArt.shot1)]
        explosion = SpriteArt.explosionFrames().map { $0.makeTexture() }
        sparkleGreen = SpriteArt.sparkleFrames(color: 0xFF60_FF90).map { $0.makeTexture() }
        sparkleGold = SpriteArt.sparkleFrames(color: 0xFFFF_D040).map { $0.makeTexture() }
        sparkleWhite = SpriteArt.sparkleFrames(color: 0xFFC0_D0FF).map { $0.makeTexture() }
        smoke = SpriteArt.smokeFrames().map { $0.makeTexture() }
        pixel = PixelCanvas(width: 2, height: 2, fill: Palette.white).makeTexture()
    }

    /// A solid nearest-filtered square, tinted through `color`.
    func block(color: UInt32, size: CGSize) -> SKSpriteNode {
        let node = SKSpriteNode(texture: pixel, color: Palette.color(color), size: size)
        node.colorBlendFactor = 1
        return node
    }
}
