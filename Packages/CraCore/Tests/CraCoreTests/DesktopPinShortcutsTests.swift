import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopPinShortcutsTests {
    private let tab = UUID(), other = UUID()
    private func press(_ key: String, ctrl: Bool = true, alt: Bool = false, shift: Bool = false) -> DesktopKeys.Press { .init(key: key, ctrl: ctrl, alt: alt, shift: shift) }
    private func note(_ p: DesktopKeys.Press) -> String? {
        let answer = DesktopPinShortcuts.record(p, for: tab, commands: [("New Tab…", [press("t")])], tabs: [(tab, [press("j")]), (other, [press("m", alt: true)])]) { $0 == other ? "Mail" : nil }
        if case .failure(let refused) = answer { return refused.note }
        return nil
    }

    @Test func aTabTakesKeysNothingElseHas() throws {
        let chord = try DesktopPinShortcuts.record(press("1", alt: true), for: tab, commands: [], tabs: []) { _ in nil }.get()
        #expect(PinnedTabShortcut.accepts(chord) && DesktopKeys.press(for: chord) == press("1", alt: true))
        #expect(note(press("j")) == nil)
    }

    @Test func itSaysWhoHasThem() {
        #expect(note(press("t")) == "“New Tab…” already uses this shortcut.")
        #expect(note(press("c")) == "“Copy” already uses this shortcut.")
        #expect(note(press("z", shift: true)) == "“Redo” already uses this shortcut.")
        #expect(note(press("m", alt: true)) == "“Mail” already uses this shortcut.")
        #expect(note(press("m", ctrl: false, alt: true)) == "Include Ctrl in your shortcut.")
        #expect(note(press(KeyChord.left)) == "Include Ctrl in your shortcut.")
    }

    @Test func aCommandDoesNotTakeATabsKeys() {
        let tabs = [(id: other, keys: [press("m")])]
        #expect(DesktopPinShortcuts.refusal(press("m"), tabs: tabs) { _ in "Mail" } == "“Mail” already uses this shortcut.")
        #expect(DesktopPinShortcuts.refusal(press("m"), tabs: tabs) { _ in nil } == "Remove this shortcut from Unavailable Tabs to use it here.")
        #expect(DesktopPinShortcuts.refusal(press("n"), tabs: tabs) { _ in nil } == nil)
    }
}
