import SpriteKit

/// Mirrors the simulation state with sprites. Nothing here changes the game rules.
extension GameScene {
    func syncWorld() {
        if renderedLevelSerial != sim.levelLoadSerial {
            rebuildLevel()
        }
        var movers: [GridMover] = [sim.player.mover]
        movers.append(contentsOf: sim.monsters.map(\.mover))
        movers.append(contentsOf: sim.bags.map(\.mover))
        terrain.update(terrain: sim.terrain, movers: movers)

        syncEmeralds()
        syncBags()
        syncGold()
        syncCherry()
        syncMonsters()
        syncPlayer()
        syncProjectile()
        syncHUD()
    }

    /// Clears every level-specific node (also used on restart / debug map load).
    func rebuildLevel() {
        renderedLevelSerial = sim.levelLoadSerial
        terrain.reset(terrain: sim.terrain, palette: sim.map.palette)
        emeraldNodes.values.forEach { $0.removeFromParent() }
        bagNodes.values.forEach { $0.removeFromParent() }
        goldNodes.values.forEach { $0.removeFromParent() }
        monsterNodes.values.forEach { $0.removeFromParent() }
        emeraldNodes.removeAll()
        bagNodes.removeAll()
        goldNodes.removeAll()
        monsterNodes.removeAll()
        fxLayer.removeAllChildren()
        world.removeAllActions()
        world.position = .zero
    }

    var dirtColors: [UInt32] {
        let palette = SpriteArt.dirtPalettes[sim.map.palette % SpriteArt.dirtPalettes.count]
        return [palette.base, palette.dark, palette.light]
    }

    // MARK: Items

    private func syncEmeralds() {
        for (cell, node) in emeraldNodes where !sim.emeralds.contains(cell) {
            node.removeFromParent()
            emeraldNodes[cell] = nil
        }
        for cell in sim.emeralds where emeraldNodes[cell] == nil {
            let node = SKSpriteNode(texture: library.emerald[0])
            node.position = GridGeometry.scenePoint(center: cell)
            itemLayer.addChild(node)
            emeraldNodes[cell] = node
        }
        let t = sim.tick
        for (cell, node) in emeraldNodes {
            let phase = (t + cell.col * 37 + cell.row * 61) % 160
            node.texture = library.emerald[phase < 8 ? 1 : 0]
        }
    }

    private func syncBags() {
        let ids = Set(sim.bags.map(\.id))
        for (id, node) in bagNodes where !ids.contains(id) {
            node.removeFromParent()
            bagNodes[id] = nil
        }
        for bag in sim.bags {
            let node: SKSpriteNode
            if let existing = bagNodes[bag.id] {
                node = existing
            } else {
                node = SKSpriteNode(texture: library.bag)
                node.zPosition = 2
                itemLayer.addChild(node)
                bagNodes[bag.id] = node
            }
            var p = GridGeometry.scenePoint(of: bag.mover)
            switch bag.state {
            case .wobbling(let left):
                // Shakes harder right before falling.
                let amplitude: CGFloat = left < BagRules.wobbleTicks / 3 ? 2 : 1
                p.x += (sim.tick / 3) % 2 == 0 ? amplitude : -amplitude
            case .falling:
                p.y += 0
            default:
                break
            }
            node.position = p
        }
    }

    private func syncGold() {
        let cells = Set(sim.goldPiles.map(\.cell))
        for (cell, node) in goldNodes where !cells.contains(cell) {
            node.removeFromParent()
            goldNodes[cell] = nil
        }
        for pile in sim.goldPiles {
            let node: SKSpriteNode
            if let existing = goldNodes[pile.cell] {
                node = existing
            } else {
                node = SKSpriteNode(texture: library.gold[0])
                node.position = GridGeometry.scenePoint(center: pile.cell)
                node.zPosition = 1
                itemLayer.addChild(node)
                goldNodes[pile.cell] = node
            }
            node.texture = library.gold[(sim.tick / 18) % 2]
            node.isHidden = pile.ticksLeft < BagRules.goldWarningTicks && (sim.tick / 5) % 2 == 0
        }
    }

    private func syncCherry() {
        cherryNode.isHidden = !sim.cherryVisible
        guard sim.cherryVisible else { return }
        var p = GridGeometry.scenePoint(center: sim.map.cherrySpot)
        p.y += (sim.tick / 20) % 2 == 0 ? 1 : 0
        cherryNode.position = p
    }

    // MARK: Monsters

    private func syncMonsters() {
        let ids = Set(sim.monsters.map(\.id))
        for (id, node) in monsterNodes where !ids.contains(id) {
            node.removeFromParent()
            monsterNodes[id] = nil
        }
        let huntActive = sim.isHuntActive
        let huntWarning = sim.hunt?.warned ?? false
        for m in sim.monsters {
            let node: SKSpriteNode
            if let existing = monsterNodes[m.id] {
                node = existing
            } else {
                node = SKSpriteNode(texture: library.lurker[0])
                node.zPosition = 3
                entityLayer.addChild(node)
                monsterNodes[m.id] = node
            }
            node.position = GridGeometry.scenePoint(of: m.mover)
            if let d = m.mover.direction, d.isHorizontal {
                node.xScale = d == .left ? -1 : 1
            }
            let frame = (sim.tick / 8 + m.id) % 2
            node.alpha = 1
            node.isHidden = false
            switch m.state {
            case .emerging(let left):
                node.texture = library.lurker[0]
                node.alpha = max(0.15, 1 - CGFloat(left) / CGFloat(MonsterRules.emergeTicks))
                node.isHidden = (sim.tick / 2) % 2 == 0
            case .transforming(_, let into):
                let swap = (sim.tick / 4) % 2 == 0
                let target = into == .gnawer ? library.gnawer[0] : library.lurker[0]
                let source = into == .gnawer ? library.lurker[0] : library.gnawer[0]
                node.texture = swap ? target : source
            case .dying(let left, let cause):
                node.alpha = CGFloat(left) / CGFloat(MonsterRules.dyingTicks)
                switch cause {
                case .eaten: node.texture = library.lurkerGhost
                default: node.texture = m.kind == .gnawer ? library.gnawerSplat : library.lurkerSplat
                }
            case .active:
                if huntActive {
                    let flash = huntWarning && (sim.tick / 6) % 2 == 0
                    node.texture = flash ? library.scaredFlash[frame] : library.scared[frame]
                } else {
                    let fast = m.kind == .gnawer ? (sim.tick / 5 + m.id) % 2 : frame
                    node.texture = m.kind == .gnawer ? library.gnawer[fast] : library.lurker[fast]
                }
            }
        }
    }

    // MARK: Player

    private func syncPlayer() {
        let player = sim.player
        playerNode.position = GridGeometry.scenePoint(of: player.mover)
        playerNode.alpha = 1
        playerNode.isHidden = false
        playerNode.yScale = 1

        if case .gameOver = sim.phase {
            playerNode.isHidden = true
            return
        }

        if !player.isAlive, case .dying(let left) = sim.phase {
            let progress = 1 - Double(left) / Double(PlayerRules.deathTicks)
            if progress < 0.35 {
                playerNode.texture = (sim.tick / 4) % 2 == 0 ? library.diggerFlash : library.digger[0]
                playerNode.zRotation = CGFloat((sim.tick / 6) % 4) * .pi / 2
            } else if progress < 0.7 {
                playerNode.texture = library.digger[0]
                playerNode.zRotation = 0
                playerNode.yScale = -1
            } else {
                let index = min(library.smoke.count - 1, Int((progress - 0.7) / 0.3 * Double(library.smoke.count)))
                playerNode.texture = library.smoke[index]
                playerNode.zRotation = 0
                playerNode.xScale = 1
            }
            return
        }

        let moving = player.mover.isMoving
        let period = player.isDigging ? 2 : 4
        playerNode.texture = library.digger[moving ? (sim.tick / period) % 2 : 0]
        switch player.facing {
        case .right: playerNode.xScale = 1; playerNode.zRotation = 0
        case .left: playerNode.xScale = -1; playerNode.zRotation = 0
        case .up: playerNode.xScale = 1; playerNode.zRotation = .pi / 2
        case .down: playerNode.xScale = 1; playerNode.zRotation = -.pi / 2
        }
        if case .intro = sim.phase, sim.introIsRespawn {
            playerNode.isHidden = (sim.tick / 6) % 2 == 0
        }

        // Dirt thrown backwards while drilling.
        if player.isDigging, moving, mode == .playing, sim.tick - lastDigEffectTick >= 6 {
            lastDigEffectTick = sim.tick
            let d = player.facing
            let tip = CGPoint(x: playerNode.position.x + CGFloat(d.dx * 7), y: playerNode.position.y - CGFloat(d.dy * 7))
            fxLayer.addChild(Effects.debris(at: tip, colors: dirtColors, count: 3, spread: 5,
                                            towards: d, seed: sim.tick))
            audio?.play(.dig)
        }
    }

    private func syncProjectile() {
        guard let shot = sim.projectile else {
            projectileNode.isHidden = true
            return
        }
        projectileNode.isHidden = false
        projectileNode.position = GridGeometry.scenePoint(unitX: shot.unitX, unitY: shot.unitY)
        projectileNode.texture = library.shot[(shot.age / 3) % 2]
    }

    // MARK: HUD

    func syncHUD() {
        let record = coordinator?.highScores.topScore ?? 0
        var huntFraction: Double?
        if let hunt = sim.hunt, sim.settings.huntDurationTicks > 0 {
            huntFraction = Double(hunt.ticksLeft) / Double(sim.settings.huntDurationTicks)
        }
        hud.update(HUDNode.Snapshot(score: sim.score.score,
                                    record: record,
                                    level: sim.levelNumber,
                                    lives: sim.score.lives,
                                    weaponReady: sim.weaponReady,
                                    weaponCharge: sim.weaponCharge,
                                    huntFraction: huntFraction,
                                    huntWarning: sim.hunt?.warned ?? false,
                                    muted: coordinator?.preferences.isMuted ?? false,
                                    tick: sim.tick))
    }
}
