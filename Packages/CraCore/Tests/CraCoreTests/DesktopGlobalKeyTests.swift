import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopGlobalKeyTests {
    private let usual = [KeyChord(key: "n", modifiers: KeyChord.Modifiers([.command, .option]).rawValue)]

    @Test func asksForTheKeysOfNewLittleWindow() throws {
        let key = try #require(DesktopGlobalKey.key(usual, enabled: true))
        #expect(key == .init(code: 0x4E, modifiers: 3, display: "Ctrl+Alt+N") && key.number == 0x34E)
        #expect(DesktopGlobalKey.key(usual, enabled: false) == nil)
        // A key alone would stop typing everywhere.
        #expect(DesktopGlobalKey.key([KeyChord(key: "n", modifiers: KeyChord.Modifiers.shift.rawValue)], enabled: true) == nil)
        #expect(DesktopGlobalKey.key([], enabled: true) == nil)
    }

    @Test func everyKeyHasItsCode() {
        for code in [0x08, 0x09, 0x1B, 0x20, 0x25, 0x2E, 0x30, 0x39, 0x41, 0x5A, 0x7B, 0xBA, 0xBB, 0xBD, 0xC0, 0xDE] {
            #expect(DesktopKeys.key(code: code).flatMap(DesktopKeys.code) == code)
        }
    }

    @Test func settingsSayWhatTheSystemAnswered() {
        func row(_ answer: DesktopGlobalKey.Answer?, on: Bool = true) -> DesktopSettings.Row {
            var settings = AppSettings()
            settings.littleWindowShortcutEverywhere = on
            return DesktopGlobalKey.row(settings, chords: usual, answer: answer)
        }
        #expect(row(.on).title == "Open Little Window when I press Ctrl+Alt+N in any app" && row(.on).detail == "Ctrl+Alt+N opens a Little Window from anywhere." && row(.on).value == "on")
        for refused in [DesktopGlobalKey.Answer.taken, .typed, .missing] { #expect(row(refused).failed == true && row(refused).detail != row(.on).detail) }
        // Asked, and nobody says how it went.
        #expect(row(.desktop).failed == nil && row(.desktop).detail.contains("desktop"))
        #expect(row(.taken, on: false).failed == nil && row(nil, on: false).value == "off")
        #expect(DesktopGlobalKey.row(AppSettings(), chords: [], answer: nil).title.contains("with a shortcut"))
    }
}
