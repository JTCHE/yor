import Foundation

/// The Mac's shortcuts on a Windows or Linux keyboard. ⌘ is Ctrl and ⇧ is Shift; ⌥⌘ is Ctrl+Alt; ⌃, which those
/// systems use for ⌘'s job, is Alt. ⌃⇧ and ⌃⌘ go where no other of Arc's shortcuts lands: Ctrl+Alt+Shift and Alt+Shift.
/// keybindings.json keeps the Mac's chords, so the file is the same on every system.
public enum DesktopKeys {
    public struct Press: Hashable, Sendable {
        public var key: String
        public var ctrl: Bool
        public var alt: Bool
        public var shift: Bool

        public init(key: String, ctrl: Bool = false, alt: Bool = false, shift: Bool = false) {
            (self.key, self.ctrl, self.alt, self.shift) = (key, ctrl, alt, shift)
        }

        /// A key as the engine tells it: its Windows virtual key code, which holds the letter the layout types. Nil for a
        /// key no shortcut uses.
        public init?(code: Int, ctrl: Bool, alt: Bool, shift: Bool) {
            guard let key = DesktopKeys.key(code: code) else { return nil }
            self.init(key: key, ctrl: ctrl, alt: alt, shift: shift)
        }

        /// As menus write it: "Ctrl+Shift+T".
        public var display: String {
            ((ctrl ? [L10n.tr("Ctrl")] : []) + (alt ? [L10n.tr("Alt")] : []) + (shift ? [L10n.tr("Shift")] : []) + [DesktopKeys.names[key].map({ L10n.lookup($0) }) ?? key.uppercased()]).joined(separator: "+")
        }
    }

    /// TabSwitcherKeys.closes on Windows' and Linux's keys: whether `press` is one of Close Tab's (`presses`) while Ctrl, or
    /// Ctrl and Alt, hold the switcher open, which count on neither side.
    public static func closesCard(_ press: Press, holding ctrl: Bool, _ alt: Bool, presses: [Press]) -> Bool {
        func bare(_ p: Press) -> Press { Press(key: p.key, ctrl: p.ctrl && !ctrl, alt: p.alt && !alt, shift: p.shift) }
        return presses.contains { bare($0) == bare(press) }
    }

    /// The press that types the Mac's `chord` here.
    public static func press(for chord: KeyChord) -> Press {
        let keys = chord.keys.intersection([.shift, .control, .option, .command])
        // ⌃Tab is Ctrl+Tab in every browser, and ⌃Space has no other meaning.
        if chord.key == KeyChord.tab || chord.key == KeyChord.space, keys.contains(.control) {
            return Press(key: chord.key, ctrl: true, alt: keys.contains(.option) || keys.contains(.command), shift: keys.contains(.shift))
        }
        // ⌘← and ⌘→ go back and forward; Ctrl with them moves by words in a text field, and Alt goes back here.
        if keys == .command, chord.key == KeyChord.left || chord.key == KeyChord.right { return Press(key: chord.key, alt: true) }
        if keys.contains(.control) {
            if keys.contains(.command) { return Press(key: chord.key, alt: true, shift: true) }
            if keys.contains(.shift) || keys.contains(.option) { return Press(key: chord.key, ctrl: true, alt: true, shift: true) }
            return Press(key: chord.key, alt: true)
        }
        return Press(key: chord.key, ctrl: keys.contains(.command), alt: keys.contains(.option), shift: keys.contains(.shift))
    }

    /// The Mac's chord a press here is recorded as; nil when no chord comes back as that press, or it has no Ctrl or Alt.
    public static func chord(for press: Press) -> KeyChord? {
        guard press.ctrl || press.alt || press.key == KeyChord.f12 else { return nil }
        var plain: KeyChord.Modifiers = press.shift ? .shift : []
        let control = plain.union(.control)
        if press.ctrl { plain.insert(.command) }
        if press.alt { plain.insert(.option) }
        // ⌘Tab and ⌘Space are macOS's own, and keybindings.json goes to the Mac too: ⌃ there.
        let tries = press.key == KeyChord.tab || press.key == KeyChord.space ? [control, plain] : [plain, control]
        return tries.map { KeyChord(key: press.key, modifiers: $0.rawValue) }.first { DesktopKeys.press(for: $0) == press }
    }

    static let names: [String: String] = [
        KeyChord.tab: L10n.key("Tab"), KeyChord.left: L10n.key("Left"), KeyChord.right: L10n.key("Right"), KeyChord.up: L10n.key("Up"), KeyChord.down: L10n.key("Down"),
        KeyChord.delete: L10n.key("Backspace"), KeyChord.forwardDelete: L10n.key("Delete"), KeyChord.f12: "F12", KeyChord.space: L10n.key("Space"), KeyChord.escape: L10n.key("Esc"),
    ]

    static func key(code: Int) -> String? {
        switch code {
        case 0x30...0x39, 0x41...0x5A: return String(UnicodeScalar(UInt8(code))).lowercased()
        case 0x60...0x69: return String(code - 0x60)
        default: return codes[code]
        }
    }

    static let codes: [Int: String] = [
        0x08: KeyChord.delete, 0x09: KeyChord.tab, 0x1B: KeyChord.escape, 0x20: KeyChord.space, 0x25: KeyChord.left, 0x26: KeyChord.up,
        0x27: KeyChord.right, 0x28: KeyChord.down, 0x2E: KeyChord.forwardDelete, 0x7B: KeyChord.f12,
        // The keypad's + and -, then the punctuation keys.
        0x6B: "=", 0x6D: "-", 0xBA: ";", 0xBB: "=", 0xBC: ",", 0xBD: "-", 0xBE: ".", 0xBF: "/", 0xC0: "`", 0xDB: "[", 0xDC: "\\", 0xDD: "]", 0xDE: "'",
    ]
}
