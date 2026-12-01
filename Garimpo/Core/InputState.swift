import Foundation

/// Held-key state, independent of the keyboard's auto-repeat.
///
/// Each physical key is a *source*; arrows and WASD map to the same directions, so releasing
/// one of two keys for the same direction keeps that direction held.
final class InputState {
    private var heldDirectionKeys: [(source: Int, direction: Direction)] = []
    private var heldFireSources: Set<Int> = []
    private var firePressedSinceLastTick = false

    var isFireHeld: Bool { !heldFireSources.isEmpty }

    /// Held directions, most recently pressed first, without duplicates.
    var heldDirections: [Direction] {
        var result: [Direction] = []
        for entry in heldDirectionKeys.reversed() where !result.contains(entry.direction) {
            result.append(entry.direction)
        }
        return result
    }

    func pressDirection(_ direction: Direction, source: Int) {
        heldDirectionKeys.removeAll { $0.source == source }
        heldDirectionKeys.append((source, direction))
    }

    func releaseDirection(source: Int) {
        heldDirectionKeys.removeAll { $0.source == source }
    }

    func pressFire(source: Int) {
        if heldFireSources.isEmpty { firePressedSinceLastTick = true }
        heldFireSources.insert(source)
    }

    func releaseFire(source: Int) {
        heldFireSources.remove(source)
    }

    /// Forgets everything (focus loss, pause, scene change).
    func clearAll() {
        heldDirectionKeys.removeAll()
        heldFireSources.removeAll()
        firePressedSinceLastTick = false
    }

    func makeTickInput() -> TickInput {
        TickInput(directions: heldDirections, fire: isFireHeld || firePressedSinceLastTick)
    }

    func endTick() {
        firePressedSinceLastTick = false
    }
}
