import Foundation

/// The digger's shot: one projectile at a time, fired forward, recharging after it is gone.
extension GameSimulation {
    /// Fraction of the recharge already done (1 = ready).
    var weaponCharge: Double {
        if projectile != nil { return 0 }
        guard settings.fireRechargeTicks > 0 else { return 1 }
        return 1 - Double(fireCooldown) / Double(settings.fireRechargeTicks)
    }

    func updateWeapon(_ input: TickInput) {
        // The recharge only runs while no shot is in flight.
        if projectile == nil, fireCooldown > 0 {
            fireCooldown -= 1
            if fireCooldown == 0 { emit(.shotReloaded) }
        }
        guard input.fire, player.isAlive, phase == .playing, projectile == nil, fireCooldown == 0 else { return }

        let direction = player.facing
        let ux = player.mover.unitX
        let uy = player.mover.unitY
        let lead = GridSpec.cell(containingUnitX: ux + direction.dx * ProjectileRules.radiusUnits,
                                 unitY: uy + direction.dy * ProjectileRules.radiusUnits)
        projectile = Projectile(unitX: ux, unitY: uy, direction: direction,
                                cell: GridSpec.contains(lead) ? lead : player.mover.nearestCell)
        fireCooldown = settings.fireRechargeTicks
        emit(.shotFired)
        checkProjectileHits()
    }

    func updateProjectile() {
        guard var shot = projectile else { return }
        shot.age += 1
        var remaining = ProjectileRules.speed
        let stepUnits = 2 * GridSpec.unitsPerPixel
        while remaining > 0 {
            let step = min(stepUnits, remaining)
            remaining -= step
            shot.unitX += shot.direction.dx * step
            shot.unitY += shot.direction.dy * step
            let lead = GridSpec.cell(containingUnitX: shot.unitX + shot.direction.dx * ProjectileRules.radiusUnits,
                                     unitY: shot.unitY + shot.direction.dy * ProjectileRules.radiusUnits)
            if lead != shot.cell {
                let blocked = !GridSpec.contains(lead)
                    || !terrain.isOpen(from: shot.cell, shot.direction)
                    || bagIndex(reserving: lead) != nil
                if blocked {
                    // Stop at the wall and explode.
                    shot.unitX -= shot.direction.dx * step
                    shot.unitY -= shot.direction.dy * step
                    projectile = nil
                    emit(.shotExploded(unitX: shot.unitX, unitY: shot.unitY, hitMonster: false))
                    return
                }
                shot.cell = lead
            }
            projectile = shot
            if checkProjectileHits() { return }
        }
        projectile = shot
    }

    @discardableResult
    func checkProjectileHits() -> Bool {
        guard let shot = projectile else { return false }
        let limit = ProjectileRules.hitDistancePixels * GridSpec.unitsPerPixel
        for i in monsters.indices where monsters[i].isAlive {
            if case .emerging = monsters[i].state { continue }
            let dx = abs(monsters[i].mover.unitX - shot.unitX)
            let dy = abs(monsters[i].mover.unitY - shot.unitY)
            if dx < limit, dy < limit {
                killMonster(at: i, cause: .shot)
                projectile = nil
                emit(.shotExploded(unitX: shot.unitX, unitY: shot.unitY, hitMonster: true))
                return true
            }
        }
        return false
    }
}
