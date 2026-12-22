@testable import CraCore
import Testing

@Suite struct DesktopKeysTests {
    private func press(_ key: String, _ keys: KeyChord.Modifiers) -> String {
        DesktopKeys.press(for: KeyChord(key: key, modifiers: keys.rawValue)).display
    }

    @Test func macChordsOnAPCKeyboard() {
        #expect(press("t", .command) == "Ctrl+T")
        #expect(press("t", [.command, .shift]) == "Ctrl+Shift+T")
        #expect(press("i", [.command, .option]) == "Ctrl+Alt+I")
        #expect(press("1", .control) == "Alt+1")
        #expect(press("1", [.control, .shift]) == "Ctrl+Alt+Shift+1")
        #expect(press("1", [.control, .command]) == "Alt+Shift+1")
        #expect(press(KeyChord.tab, [.control, .shift]) == "Ctrl+Shift+Tab")
        #expect(press(KeyChord.space, .control) == "Ctrl+Space")
        #expect(press(KeyChord.left, .command) == "Alt+Left")
        #expect(press(KeyChord.left, [.command, .option]) == "Ctrl+Alt+Left")
        #expect(press(KeyChord.f12, []) == "F12")
    }

    @Test func engineKeysAreTheSamePresses() {
        #expect(DesktopKeys.Press(code: 0x54, ctrl: true, alt: false, shift: false) == DesktopKeys.press(for: KeyChord(key: "t", modifiers: KeyChord.Modifiers.command.rawValue)))
        #expect(DesktopKeys.Press(code: 0x31, ctrl: false, alt: true, shift: false)?.display == "Alt+1")
        #expect(DesktopKeys.Press(code: 0x61, ctrl: true, alt: false, shift: false)?.display == "Ctrl+1")
        #expect(DesktopKeys.Press(code: 0xBB, ctrl: true, alt: false, shift: false)?.display == "Ctrl+=")
        #expect(DesktopKeys.Press(code: 0x25, ctrl: false, alt: true, shift: false)?.display == "Alt+Left")
        #expect(DesktopKeys.Press(code: 0x7B, ctrl: false, alt: false, shift: false)?.display == "F12")
        #expect(DesktopKeys.Press(code: 0xE8, ctrl: true, alt: false, shift: false) == nil)
    }
}
