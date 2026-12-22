import Foundation

/// The keys on a tooltip of the Windows and Linux interface while the keyboard is used (TooltipKeys): each cap is down while its
/// key is held, wherever the keys go, and the shortcut's own press sends the tip away. The shell sees every key; the
/// interface only those pressed in it.
public struct DesktopTip: Encodable, Equatable, Sendable {
    /// As the tip shows them: "Ctrl+Shift+C".
    public let keys: String
    /// The modifiers held: cra_shell_key's 1 Ctrl, 2 Alt, 4 Shift.
    public private(set) var held: Int
    /// The shortcut was typed: every cap is down, and the tip is on its way out.
    public private(set) var fired: Bool?
    /// Another key was: it goes at once.
    public private(set) var gone: Bool?

    public init(keys: String, held: Int = 0) {
        self.keys = keys
        self.held = held & 7
    }

    /// Windows' virtual key codes of the three.
    private static let modifiers = [0x11: 1, 0xA2: 1, 0xA3: 1, 0x12: 2, 0xA4: 2, 0xA5: 2, 0x10: 4, 0xA0: 4, 0xA1: 4]

    /// The key `code` went down, or up, with `held` down then.
    public mutating func key(_ code: Int, held: Int, up: Bool = false) {
        guard fired != true, gone != true else { return }
        let held = held & 7
        if let own = Self.modifiers[code] {
            self.held = up ? held & ~own : held | own
        } else if !up {
            let press = DesktopKeys.Press(code: code, ctrl: held & 1 != 0, alt: held & 2 != 0, shift: held & 4 != 0)
            if press?.display == keys { fired = true } else { gone = true }
        }
    }

    /// The window isn't in front: keys let go elsewhere are told to nobody.
    public mutating func left() { if fired != true { held = 0 } }
}
