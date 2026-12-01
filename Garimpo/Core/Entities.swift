import Foundation

struct Player: Equatable {
    var mover: GridMover
    /// Direction the digger points at; shots travel this way.
    var facing: Direction = .right
    var isAlive = true
    /// Speed of the current move, in units per tick.
    var moveSpeed = PlayerRules.walkSpeed
    var isDigging = false
    var pushingBagID: Int?

    init(cell: GridPoint) {
        mover = GridMover(cell: cell)
    }
}

/// The two monster forms. Names are this game's own:
/// - `lurker` ("Espreitador"): only travels through existing tunnels and chases the player.
/// - `gnawer` ("Roedor"): the aggressive form, digs its own way straight at the player.
enum MonsterKind: Equatable {
    case lurker, gnawer
}

enum KillCause: Equatable {
    case shot, bag, eaten
}

enum MonsterState: Equatable {
    /// Materialising at an entry point; harmless and immune.
    case emerging(ticksLeft: Int)
    case active
    /// Changing form; stands still but is still dangerous.
    case transforming(ticksLeft: Int, into: MonsterKind)
    /// Already counted as killed; only plays its animation.
    case dying(ticksLeft: Int, cause: KillCause)
}

struct Monster: Equatable {
    let id: Int
    var kind: MonsterKind
    var state: MonsterState
    var mover: GridMover
    var lastDirection: Direction?
    var gnawerTicksLeft = 0
    var stuckTicks = 0
    var wantsTransform = false

    var isAlive: Bool {
        if case .dying = state { return false }
        return true
    }

    /// Whether contact with the player matters (kills outside the hunt, can be caught during it).
    var isTangible: Bool {
        switch state {
        case .active, .transforming: return true
        case .emerging, .dying: return false
        }
    }
}

enum BagState: Equatable {
    case resting
    case wobbling(ticksLeft: Int)
    case pushed
    case falling(cellsFallen: Int)
}

struct Bag: Equatable {
    let id: Int
    var mover: GridMover
    var state: BagState
    var speed = 0

    var isFalling: Bool {
        if case .falling = state { return true }
        return false
    }
}

struct GoldPile: Equatable {
    let cell: GridPoint
    var ticksLeft: Int
    var age = 0
}

struct Projectile: Equatable {
    var unitX: Int
    var unitY: Int
    var direction: Direction
    /// Cell containing the projectile's leading edge.
    var cell: GridPoint
    var age = 0
}

/// The hunt ("caçada") started by the cherries: monsters flee and can be caught by contact.
struct HuntState: Equatable {
    var ticksLeft: Int
    var catches = 0
    var warned = false
}
