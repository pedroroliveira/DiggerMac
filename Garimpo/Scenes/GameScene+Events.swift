import SpriteKit

/// Turns simulation events into sounds, music changes and visual effects.
extension GameScene {
    func handleEvents(_ events: [GameEvent]) {
        for event in events {
            #if DEBUG
            let key = String(describing: event).split(separator: "(").first.map(String.init) ?? "?"
            eventCounts[key, default: 0] += 1
            #endif
            handle(event)
        }
    }

    private func point(_ cell: GridPoint) -> CGPoint { GridGeometry.scenePoint(center: cell) }

    private func bagPoint(_ id: Int) -> CGPoint? {
        sim.bags.first(where: { $0.id == id }).map { GridGeometry.scenePoint(of: $0.mover) }
    }

    private func handle(_ event: GameEvent) {
        let audio = self.audio
        switch event {
        case .levelStarted:
            audio?.playMusic(.main)
        case .playerDug:
            audio?.play(.dig)
        case .emeraldCollected(let cell, _, let position):
            audio?.play(.emerald(step: max(0, position - 1)))
            fxLayer.addChild(Effects.sparkle(at: point(cell), textures: library.sparkleGreen))
        case .emeraldStreakBonus(let points):
            audio?.play(.emeraldStreak)
            fxLayer.addChild(Effects.popup("+\(points)", at: playerNode.position, color: Palette.green))
        case .emeraldDestroyed(let cell):
            fxLayer.addChild(Effects.debris(at: point(cell), colors: [0xFF30_E060, 0xFF10_8030, Palette.white],
                                            count: 6, spread: 6, towards: nil, seed: cell.col * 31 + cell.row))
        case .goldCollected(let cell, let points):
            audio?.play(.gold)
            fxLayer.addChild(Effects.sparkle(at: point(cell), textures: library.sparkleGold))
            fxLayer.addChild(Effects.popup("+\(points)", at: point(cell)))
        case .goldEaten(let cell):
            audio?.play(.goldEaten)
            fxLayer.addChild(Effects.sparkle(at: point(cell), textures: library.sparkleWhite))
        case .goldExpired(let cell):
            fxLayer.addChild(Effects.sparkle(at: point(cell), textures: library.sparkleWhite))
        case .bagPushed:
            break
        case .bagWobbling:
            audio?.play(.wobble)
        case .bagFalling:
            audio?.play(.bagFall)
        case .bagLanded(let id):
            audio?.play(.bagLand)
            if let p = bagPoint(id) {
                fxLayer.addChild(Effects.debris(at: CGPoint(x: p.x, y: p.y - 7), colors: dirtColors, count: 5,
                                                spread: 5, towards: nil, seed: id))
            }
            world.run(Effects.shake(world, strength: 1, times: 2))
        case .bagBroke(let id, let cell):
            audio?.play(.bagBreak)
            fxLayer.addChild(Effects.coins(at: point(cell), seed: id))
            world.run(Effects.shake(world, strength: 1, times: 4))
        case .shotFired:
            audio?.play(.fire)
        case .shotReloaded:
            audio?.play(.reload)
        case .shotExploded(let x, let y, _):
            audio?.play(.shotHit)
            fxLayer.addChild(Effects.explosion(at: GridGeometry.scenePoint(unitX: x, unitY: y)))
        case .monsterEmerging(_, let cell):
            audio?.play(.monsterSpawn)
            fxLayer.addChild(Effects.sparkle(at: point(cell), textures: library.sparkleWhite))
        case .monsterTransforming:
            audio?.play(.monsterTransform)
        case .monsterKilled(_, let cause, let points, let x, let y):
            let p = GridGeometry.scenePoint(unitX: x, unitY: y)
            audio?.play(cause == .eaten ? .monsterCaught : .monsterKilled)
            fxLayer.addChild(Effects.popup("+\(points)", at: p, color: cause == .eaten ? Palette.cyan : Palette.gold))
        case .playerDied:
            audio?.stopMusic()
            audio?.play(.playerDeath)
            world.run(Effects.shake(world, strength: 2, times: 6))
        case .playerRespawned:
            audio?.playMusic(.main)
        case .extraLife:
            audio?.play(.extraLife)
            fxLayer.addChild(Effects.popup("VIDA EXTRA!", at: CGPoint(x: 160, y: 150), color: Palette.green))
        case .cherryAppeared:
            audio?.play(.cherryAppear)
            fxLayer.addChild(Effects.sparkle(at: point(sim.map.cherrySpot), textures: library.sparkleGold))
        case .cherryCollected(let cell, let points):
            fxLayer.addChild(Effects.popup("+\(points)", at: point(cell), color: Palette.red))
        case .huntStarted:
            audio?.play(.huntStart)
            audio?.playMusic(.hunt)
            fxLayer.addChild(Effects.flash(size: GridGeometry.fieldSize, color: 0xFF60_A0FF))
        case .huntWarning:
            audio?.play(.huntWarning)
        case .huntEnded:
            audio?.play(.huntEnd)
            if sim.phase == .playing { audio?.playMusic(.main) }
        case .levelCleared:
            audio?.stopMusic()
            audio?.play(.levelClear)
        case .gameOver:
            break
        }
    }
}
