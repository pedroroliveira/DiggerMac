import SpriteKit

/// What the overlay layer shows; rebuilt only when this value changes.
enum OverlayContent: Equatable {
    case none
    case levelIntro(level: Int, name: String)
    case respawn(lives: Int)
    case cleared(level: Int, score: Int)
    case paused(audio: String)
    case gameOver(score: Int)
    case initials(text: String, cursor: Int, score: Int)
    case ranking(highlight: Int?, score: Int)
}

extension GameScene {
    var desiredOverlay: OverlayContent {
        switch mode {
        case .paused:
            return .paused(audio: coordinator?.audioStatusLine ?? "")
        case .enteringInitials:
            return .initials(text: initials.text, cursor: initials.cursor, score: finalScore)
        case .ranking:
            return .ranking(highlight: rankingHighlight, score: finalScore)
        case .gameOver:
            return .gameOver(score: finalScore)
        case .playing:
            switch sim.phase {
            case .intro:
                return sim.introIsRespawn ? .respawn(lives: sim.score.lives)
                                          : .levelIntro(level: sim.levelNumber, name: sim.map.name)
            case .cleared:
                return .cleared(level: sim.levelNumber, score: sim.score.score)
            default:
                return .none
            }
        }
    }

    func refreshOverlay() {
        let content = desiredOverlay
        guard content != overlayContent else { return }
        overlayContent = content
        overlayLayer.removeAllChildren()
        guard let node = makeOverlay(content) else { return }
        overlayLayer.addChild(node)
    }

    private func makeOverlay(_ content: OverlayContent) -> SKNode? {
        typealias L = Panels.Line
        switch content {
        case .none:
            return nil
        case .levelIntro(let level, let name):
            let difficulty = level > sim.maps.count ? "RODADA \((level - 1) / sim.maps.count + 1)" : ""
            var lines = [L("FASE \(level)", color: Palette.gold, scale: 2), L(name.uppercased(), color: Palette.white)]
            if !difficulty.isEmpty { lines.append(L(difficulty, color: Palette.amber)) }
            lines += [L(""), L("PREPARE-SE!", color: Palette.green)]
            return Panels.panel(lines, minWidth: 150)
        case .respawn(let lives):
            return Panels.panel([L(lives == 1 ? "ULTIMA VIDA!" : "VIDAS: \(lives)",
                                   color: lives == 1 ? Palette.red : Palette.gold, scale: 2),
                                 L(""), L("PREPARE-SE!", color: Palette.green)], minWidth: 140)
        case .cleared(let level, let score):
            return Panels.panel([L("FASE \(level) CONCLUIDA!", color: Palette.green, scale: 1),
                                 L(""), L(String(format: "PONTOS %06d", score), color: Palette.white)], minWidth: 150)
        case .paused(let audio):
            return Panels.panel([L("PAUSA", color: Palette.gold, scale: 2), L(""),
                                 L("P / ESC / ENTER - CONTINUAR"), L("Q - VOLTAR AO MENU"),
                                 L("M - SOM   T - MUSICA   +/- VOLUME"), L(""),
                                 L(audio, color: Palette.gray)], minWidth: 200)
        case .gameOver(let score):
            return Panels.panel([L("FIM DE JOGO", color: Palette.red, scale: 2), L(""),
                                 L(String(format: "PONTOS %06d", score), color: Palette.white), L(""),
                                 L("R - JOGAR DE NOVO", color: Palette.gold), L("ENTER - MENU", color: Palette.gold)],
                                minWidth: 170)
        case .initials(let text, let cursor, let score):
            return initialsPanel(text: text, cursor: cursor, score: score)
        case .ranking(let highlight, let score):
            return rankingPanel(highlight: highlight, score: score)
        }
    }

    private func initialsPanel(text: String, cursor: Int, score: Int) -> SKNode {
        typealias L = Panels.Line
        // Seven empty lines (35 px) leave room for the big letters between the texts.
        let node = Panels.panel([L("NOVO RECORDE!", color: Palette.green, scale: 2),
                                 L(String(format: "%06d PONTOS", score), color: Palette.white)]
                                + Array(repeating: L(""), count: 7)
                                + [L("DIGITE SUAS INICIAIS", color: Palette.lightGray),
                                   L("↑↓ LETRA  ←→ POSICAO  ENTER OK", color: Palette.gray)], minWidth: 210)
        let letters = Array(text)
        for i in 0..<3 {
            let x = CGFloat(i - 1) * 24
            let letter = PixelLabel(String(letters[i]), color: i == cursor ? Palette.gold : Palette.white,
                                    scale: 3, alignment: .center)
            letter.position = CGPoint(x: x, y: -2)
            node.addChild(letter)
            let underline = library.block(color: i == cursor ? Palette.gold : Palette.gray, size: CGSize(width: 16, height: 2))
            underline.position = CGPoint(x: x, y: -17)
            if i == cursor {
                underline.run(.repeatForever(.sequence([.fadeAlpha(to: 0.2, duration: 0.25), .fadeAlpha(to: 1, duration: 0.25)])))
            }
            node.addChild(underline)
        }
        return node
    }

    private func rankingPanel(highlight: Int?, score: Int) -> SKNode {
        typealias L = Panels.Line
        let entries = coordinator?.highScores.entries ?? []
        var lines = [L("RANKING", color: Palette.gold, scale: 1)]
        for i in 0..<HighScoreTable.capacity {
            let text: String
            if i < entries.count {
                let e = entries[i]
                text = String(format: "%2d  %@  %06d  F%02d", i + 1, e.initials, min(e.score, 999_999), min(e.level, 99))
            } else {
                text = String(format: "%2d  ---  ------  ---", i + 1)
            }
            lines.append(L(text, color: i == highlight ? Palette.green : Palette.white))
        }
        lines.append(L(""))
        lines.append(L("R - JOGAR DE NOVO   ENTER - MENU", color: Palette.gold))
        return Panels.panel(lines, minWidth: 200, padding: 5)
    }
}
