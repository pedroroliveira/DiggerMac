import AppKit
import SpriteKit

/// Hardware-independent key codes (ANSI layout positions) used by the game.
enum KeyCode {
    static let a: UInt16 = 0, s: UInt16 = 1, d: UInt16 = 2, f: UInt16 = 3, h: UInt16 = 4, g: UInt16 = 5
    static let z: UInt16 = 6, x: UInt16 = 7, c: UInt16 = 8, v: UInt16 = 9, b: UInt16 = 11, q: UInt16 = 12
    static let w: UInt16 = 13, e: UInt16 = 14, r: UInt16 = 15, y: UInt16 = 16, t: UInt16 = 17
    static let one: UInt16 = 18, two: UInt16 = 19, three: UInt16 = 20, four: UInt16 = 21
    static let six: UInt16 = 22, five: UInt16 = 23, equal: UInt16 = 24, nine: UInt16 = 25
    static let seven: UInt16 = 26, minus: UInt16 = 27, eight: UInt16 = 28, zero: UInt16 = 29
    static let o: UInt16 = 31, u: UInt16 = 32, i: UInt16 = 34, p: UInt16 = 35, returnKey: UInt16 = 36
    static let l: UInt16 = 37, j: UInt16 = 38, k: UInt16 = 40, n: UInt16 = 45, m: UInt16 = 46
    static let tab: UInt16 = 48, space: UInt16 = 49, delete: UInt16 = 51, escape: UInt16 = 53
    static let keypadPlus: UInt16 = 69, keypadMinus: UInt16 = 78, keypadEnter: UInt16 = 76
    static let f1: UInt16 = 122
    static let left: UInt16 = 123, right: UInt16 = 124, down: UInt16 = 125, up: UInt16 = 126

    static let digitKeys: [UInt16] = [one, two, three, four, five, six, seven, eight, nine]
}

/// A key press reduced to what the game needs (so tests and the autopilot can synthesise it).
struct KeyEvent {
    var keyCode: UInt16
    var characters: String
    var isRepeat: Bool

    init(keyCode: UInt16, characters: String = "", isRepeat: Bool = false) {
        self.keyCode = keyCode
        self.characters = characters
        self.isRepeat = isRepeat
    }

    init(_ event: NSEvent) {
        keyCode = event.keyCode
        characters = event.charactersIgnoringModifiers ?? ""
        isRepeat = event.isARepeat
    }

    /// Movement directions: arrows and WASD.
    var direction: Direction? {
        switch keyCode {
        case KeyCode.up, KeyCode.w: return .up
        case KeyCode.down, KeyCode.s: return .down
        case KeyCode.left, KeyCode.a: return .left
        case KeyCode.right, KeyCode.d: return .right
        default: return nil
        }
    }

    var isFire: Bool { keyCode == KeyCode.space || keyCode == KeyCode.f1 }
    var isConfirm: Bool { keyCode == KeyCode.returnKey || keyCode == KeyCode.keypadEnter }
    var isPause: Bool { keyCode == KeyCode.p || keyCode == KeyCode.escape }
    var isVolumeUp: Bool { keyCode == KeyCode.equal || keyCode == KeyCode.keypadPlus }
    var isVolumeDown: Bool { keyCode == KeyCode.minus || keyCode == KeyCode.keypadMinus }

    /// Letter or digit typed (for initials).
    var typedCharacter: Character? {
        guard let ch = characters.uppercased().first, ch.isASCII, ch.isLetter || ch.isNumber else { return nil }
        return ch
    }

    var digit: Int? {
        KeyCode.digitKeys.firstIndex(of: keyCode).map { $0 + 1 }
    }
}

/// Implemented by scenes that react to the keyboard.
@MainActor
protocol SceneKeyHandling: AnyObject {
    func handleKeyDown(_ event: KeyEvent)
    func handleKeyUp(_ event: KeyEvent)
    /// Window or app lost focus: forget held keys (and pause gameplay).
    func handleFocusLoss()
}

/// The SKView that receives keyboard events and forwards them to the active scene.
@MainActor
final class GameView: SKView {
    weak var keyTarget: SceneKeyHandling?

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            super.keyDown(with: event)
            return
        }
        keyTarget?.handleKeyDown(KeyEvent(event))
    }

    override func keyUp(with event: NSEvent) {
        keyTarget?.handleKeyUp(KeyEvent(event))
    }

    // Keep the cursor-free arcade feel and avoid beeps on unhandled keys.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        super.performKeyEquivalent(with: event)
    }
}
