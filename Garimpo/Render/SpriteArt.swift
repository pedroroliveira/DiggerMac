import Foundation

/// Original pixel art for Garimpo. Every sprite is 16×16 unless noted, drawn facing right
/// (the digger) or front-on (everything else).
enum SpriteArt {
    // MARK: - Digger (player)

    static let diggerPalette: [Character: UInt32] = [
        "K": 0xFF1C_0E06, "Y": 0xFFF2_C230, "W": 0xFFFF_F0A8, "O": 0xFFC4_761C,
        "b": 0xFF5A_A8E8, "w": 0xFFE8_F6FF, "s": 0xFF6C_7480, "S": 0xFFD8_E0E8,
        "h": 0xFFB4_B4B4, "g": 0xFF3A_3A3A,
    ]

    static let digger0 = PixelArt([
        "................",
        "...KKKKK........",
        "...KbbwK........",
        "...KbbbK........",
        "..KKKKKKKK......",
        ".KYYYYYYYYKK....",
        ".KYWYYYYYYKsK...",
        ".KYYYYYYYYKSsKK.",
        ".KYYYYYYYYKsSsSK",
        ".KYYYYYYYYKSsKK.",
        ".KOOOOOOOOKsK...",
        ".KKKKKKKKKKK....",
        "...KK....KK.....",
        "..KhgK..KhgK....",
        "..KghK..KghK....",
        "...KK....KK.....",
    ], palette: diggerPalette)

    static let digger1 = digger0.replacingRows([
        6: ".KYWYYYYYYKSK...",
        7: ".KYYYYYYYYKsSKK.",
        8: ".KYYYYYYYYKSsSsK",
        9: ".KYYYYYYYYKsSKK.",
        10: ".KOOOOOOOOKSK...",
        13: "..KghK..KghK....",
        14: "..KhgK..KhgK....",
    ])

    /// Small icon for the lives counter (12×8).
    static let lifeIcon = PixelArt([
        "..KKKK......",
        "..KbbK......",
        ".KKKKKKKK...",
        "KYYYYYYYKsK.",
        "KYYYYYYYKSsK",
        "KOOOOOOOKsK.",
        "KKKKKKKKKK..",
        ".KgK..KgK...",
    ], palette: diggerPalette)

    // MARK: - Monsters

    static let lurkerPalette: [Character: UInt32] = [
        "K": 0xFF1A_0820, "m": 0xFF9A_48D0, "l": 0xFFD8_A8F8, "W": 0xFFFF_FFFF,
        "d": 0xFF4A_1040, "f": 0xFF6A_2890,
    ]

    static let lurker0 = PixelArt([
        "................",
        ".....KKKKKK.....",
        "...KKmmmmmmKK...",
        "..KmlmmmmmmmmK..",
        ".KmlmWWmmmWWmmK.",
        ".KmmWWWWmWWWWmK.",
        "KmmmWWKKmWWKKmmK",
        "KmmmWWKKmWWKKmmK",
        "KmmmmWWmmmWWmmmK",
        "KmmmmmmmmmmmmmmK",
        "KmmmmKddddKmmmmK",
        ".KmmmmmmmmmmmmK.",
        "..KmmmmmmmmmmK..",
        "...KmmKKKKmmK...",
        "..KffK....KffK..",
        "..KKKK....KKKK..",
    ], palette: lurkerPalette)

    static let lurker1 = lurker0.replacingRows([
        6: "KmmmKKWWmKKWWmmK",
        7: "KmmmKKWWmKKWWmmK",
        14: "...KffK..KffK...",
        15: "...KKKK..KKKK...",
    ])

    static let gnawerPalette: [Character: UInt32] = [
        "K": 0xFF20_0804, "m": 0xFFD8_481C, "l": 0xFFFF_9A60, "W": 0xFFFF_FFF0,
        "r": 0xFF60_0010, "f": 0xFF90_2810,
    ]

    static let gnawer0 = PixelArt([
        "................",
        ".....KKKKKK.....",
        "...KKmmmmmmKK...",
        "..KmlKmmmmKmmK..",
        ".KmlmmKmmKmmmmK.",
        ".KmmWWWWmWWWWmK.",
        "KmmmWKKWmWKKWmmK",
        "KmmmWKKWmWKKWmmK",
        "KmmmmWWmmmWWmmmK",
        "KmKWWKWWKWWKWKmK",
        "KmKrrrrrrrrrrKmK",
        ".KmKWKWWKWWKKmK.",
        "..KmmmmmmmmmmK..",
        "...KmmKKKKmmK...",
        "..KffK....KffK..",
        "..KKKK....KKKK..",
    ], palette: gnawerPalette)

    static let gnawer1 = gnawer0.replacingRows([
        9: "KmKKKKKKKKKKKKmK",
        10: "KmKWWWWWWWWWWKmK",
        11: ".KmKKKKKKKKKKmK.",
        14: "...KffK..KffK...",
        15: "...KKKK..KKKK...",
    ])

    static let scaredPalette: [Character: UInt32] = [
        "K": 0xFF08_0C30, "m": 0xFF30_58D8, "l": 0xFF90_B0FF, "W": 0xFFFF_FFFF,
        "d": 0xFF10_1850, "f": 0xFF20_40A0,
    ]

    static let scared0 = PixelArt([
        "................",
        ".....KKKKKK.....",
        "...KKmmmmmmKK...",
        "..KmlmmmmmmmmK..",
        ".KmlmWWmmmWWmmK.",
        ".KmmWKKWmWKKWmK.",
        "KmmmWWWWmWWWWmmK",
        "KmmmWWWWmWWWWmmK",
        "KmmmmWWmmmWWmmmK",
        "KmmmmmmmmmmmmmmK",
        "KmmWmmWmmWmmWmmK",
        ".KmmmmmmmmmmmmK.",
        "..KmmmmmmmmmmK..",
        "...KmmKKKKmmK...",
        "..KffK....KffK..",
        "..KKKK....KKKK..",
    ], palette: scaredPalette)

    static let scared1 = scared0.replacingRows([
        10: "KmmmWmmWmmWmmWmK",
        14: "...KffK..KffK...",
        15: "...KKKK..KKKK...",
    ])

    static let scaredFlashChanges: [Character: UInt32] = [
        "K": 0xFF50_3050, "m": 0xFFF0_F0FF, "l": 0xFFFF_FFFF, "W": 0xFFFF_5050, "f": 0xFFC0_C0D8,
    ]

    static let splat = PixelArt([
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "....KKKKKKKK....",
        "..KKmmmmmmmmKK..",
        ".KmmmKmmmmKmmmK.",
        "KmmmmmmmmmmmmmmK",
        ".KKKKKKKKKKKKKK.",
    ], palette: lurkerPalette)

    // MARK: - Items

    static let bag = PixelArt([
        "................",
        "......KKKK......",
        ".....KhhhhK.....",
        "......KhhK......",
        ".....KbbbbK.....",
        "....KbbbbbbK....",
        "...KbbbybbbbK...",
        "..KlbbyyyybbbK..",
        "..KlbybybbbbbK..",
        ".KbbbbyyybbbbbK.",
        ".KbbbbbybybbbbK.",
        ".KbbbyyyybbbbdK.",
        ".KbbbbbybbbbddK.",
        "..KbbbbbbbbddK..",
        "...KKKKKKKKKK...",
        "................",
    ], palette: [
        "K": 0xFF2A_1408, "b": 0xFFA0_602A, "d": 0xFF6E_3C18, "l": 0xFFD0_9050,
        "h": 0xFFD8_B070, "y": 0xFFFF_D020,
    ])

    static let goldPalette: [Character: UInt32] = [
        "K": 0xFF3A_2006, "y": 0xFFF0_C020, "Y": 0xFFFF_F080, "o": 0xFFB0_7010, "w": 0xFFFF_FFFF,
    ]

    static let gold0 = PixelArt([
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "........w.......",
        "......KKK.......",
        ".....KyYyK.KK...",
        "...KKyYYyyKyyK..",
        "..KyyYyyyoyYyyK.",
        ".KyYYyyoyyyyoyK.",
        ".KoyyoyyoyyoyoK.",
        "..KKKKKKKKKKKK..",
    ], palette: goldPalette)

    static let gold1 = gold0.replacingRows([
        8: "................",
        12: "..KyyYyyyoyYwyK.",
    ])

    static let emeraldPalette: [Character: UInt32] = [
        "K": 0xFF04_2010, "g": 0xFF10_8030, "G": 0xFF30_E060, "W": 0xFFE0_FFE8,
    ]

    static let emerald0 = PixelArt([
        "................",
        "................",
        "................",
        "................",
        ".....KKKKKK.....",
        "....KgGGGGgK....",
        "...KgGWGGGGgK...",
        "..KgGWGGGGGGgK..",
        "..KggggggggggK..",
        "...KgGGGGGGgK...",
        "....KgGGGGgK....",
        ".....KgGGgK.....",
        "......KggK......",
        ".......KK.......",
        "................",
        "................",
    ], palette: emeraldPalette)

    static let emerald1 = emerald0.replacingRows([
        5: "....KgWGGGgK....",
        6: "...KgWWWGGGgK...",
    ])

    static let cherry = PixelArt([
        "................",
        "..........LL....",
        ".........LLgL...",
        "........g.LL....",
        ".......g..g.....",
        "......g...g.....",
        ".....g.....g....",
        "....g......g....",
        "..KKKK...KKKK...",
        ".KrrWrK.KrrWrK..",
        ".KrWrrK.KrWrrK..",
        ".KrrrrK.KrrrrK..",
        ".KdrrdK.KdrrdK..",
        "..KddK...KddK...",
        "...KK.....KK....",
        "................",
    ], palette: [
        "K": 0xFF20_0808, "r": 0xFFE0_2030, "W": 0xFFFF_C0C0, "d": 0xFF90_1020,
        "g": 0xFF60_A030, "L": 0xFF40_C040,
    ])

    // MARK: - Shot (8×8)

    static let shot0 = PixelArt([
        "........",
        "...oo...",
        "..oYYo..",
        ".oYWWYo.",
        ".oYWWYo.",
        "..oYYo..",
        "...oo...",
        "........",
    ], palette: ["o": 0xFFFF_6010, "Y": 0xFFFF_E060, "W": 0xFFFF_FFFF])

    static let shot1 = shot0.recolored(["o": 0xFFFF_2040, "Y": 0xFFFF_B030])

    // MARK: - Dirt tile (16×16): b base, d dark, l light, a accent

    static let dirtTile: [String] = [
        "bbbbbbdbbbbbbbbb",
        "bllbbbbbbbabbbdb",
        "bldbbbbbbaadbbbb",
        "bbdbbblbbbddbbbb",
        "bbbbblldbbbbbbbb",
        "dbbbbbddbbbbbllb",
        "bbbabbbbbbbbbldd",
        "bbaadbbbbbdbbbdb",
        "bbbddbbbbbbbbbbb",
        "bbbbbbbbllbbbabb",
        "blbbbbbbldbbaadb",
        "bddbbdbbbdbbbddb",
        "bbbbbbbbbbbbbbbb",
        "bbbbbllbbbbdbbbl",
        "bbabbldbbbbbbbbd",
        "baadbbdbbbablbbb",
    ]

    struct DirtPalette {
        let base: UInt32
        let dark: UInt32
        let light: UInt32
        let accent: UInt32
        let edge: UInt32
    }

    static let dirtPalettes: [DirtPalette] = [
        DirtPalette(base: 0xFFB4_642C, dark: 0xFF84_401C, light: 0xFFD8_8C48, accent: 0xFFA0_2C1C, edge: 0xFF4A_2410),
        DirtPalette(base: 0xFFA0_3C28, dark: 0xFF6C_2014, light: 0xFFC8_643C, accent: 0xFFD8_9048, edge: 0xFF3C_100A),
        DirtPalette(base: 0xFFB8_8C40, dark: 0xFF7C_5820, light: 0xFFDC_B464, accent: 0xFFA8_4C24, edge: 0xFF4A_3410),
        DirtPalette(base: 0xFF8C_4A34, dark: 0xFF5A_2A1C, light: 0xFFB4_704C, accent: 0xFFC8_4830, edge: 0xFF30_1410),
    ]

    /// The tile decoded once into a flat lookup table (0 base, 1 dark, 2 light, 3 accent).
    private static let dirtTileCodes: [UInt8] = dirtTile.flatMap { row in
        row.map { ch -> UInt8 in
            switch ch {
            case "d": return 1
            case "l": return 2
            case "a": return 3
            default: return 0
            }
        }
    }

    static func dirtColor(x: Int, y: Int, palette: DirtPalette) -> UInt32 {
        let code = dirtTileCodes[(((y % 16) + 16) % 16) * 16 + ((x % 16) + 16) % 16]
        switch code {
        case 1: return palette.dark
        case 2: return palette.light
        case 3: return palette.accent
        default: return palette.base
        }
    }

    // MARK: - Procedural effects

    /// Expanding burst used for shot impacts.
    static func explosionFrames() -> [PixelCanvas] {
        let colors: [UInt32] = [0xFFFF_FFFF, 0xFFFF_E060, 0xFFFF_9020, 0xFFE0_3020]
        return (0..<4).map { frame in
            let c = PixelCanvas(width: 16, height: 16)
            let outer = 2.5 + Double(frame) * 1.8
            let inner = frame == 0 ? -1 : outer - 2.2
            for y in 0..<16 {
                for x in 0..<16 {
                    let dx = Double(x) - 7.5, dy = Double(y) - 7.5
                    let d = (dx * dx + dy * dy).squareRoot()
                    guard d <= outer, d > inner else { continue }
                    if frame >= 2, (x + y + frame) % 3 == 0 { continue }
                    let t = (d - max(inner, 0)) / max(outer - max(inner, 0), 0.1)
                    let idx = min(colors.count - 1, frame / 2 + (t > 0.6 ? 1 : 0))
                    c[x, y] = colors[idx]
                }
            }
            return c
        }
    }

    /// Four-point sparkle (8×8) in three sizes.
    static func sparkleFrames(color: UInt32) -> [PixelCanvas] {
        let sizes = [1, 2, 3, 1]
        return sizes.map { size in
            let c = PixelCanvas(width: 8, height: 8)
            c[3, 3] = Palette.white; c[4, 4] = Palette.white; c[3, 4] = Palette.white; c[4, 3] = Palette.white
            for k in 1...size {
                c[3, 3 - k] = color; c[4, 4 + k] = color; c[3 - k, 4] = color; c[4 + k, 3] = color
            }
            return c
        }
    }

    /// Grey smoke puff frames (16×16) for the digger's demise.
    static func smokeFrames() -> [PixelCanvas] {
        let tones: [UInt32] = [0xFFE0_E0E0, 0xFFB0_B0B0, 0xFF80_8080, 0xFF58_5858]
        let blobs: [(Double, Double, Double)] = [(7.5, 9, 4), (4.5, 7, 3), (10.5, 7, 3), (7.5, 5, 3.2)]
        return (0..<4).map { frame in
            let c = PixelCanvas(width: 16, height: 16)
            let grow = Double(frame) * 0.6
            for y in 0..<16 {
                for x in 0..<16 {
                    for (bx, by, r) in blobs {
                        let dx = Double(x) - bx, dy = Double(y) - (by - Double(frame))
                        let d = (dx * dx + dy * dy).squareRoot()
                        if d <= r + grow {
                            let shade = d > r + grow - 1.2 ? 1 : 0
                            c[x, y] = tones[min(3, frame / 2 + shade + (frame == 3 && (x + y) % 2 == 0 ? 1 : 0))]
                            break
                        }
                    }
                }
            }
            return c
        }
    }
}
