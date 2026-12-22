import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopSettingsTests {
    private static let ids = DesktopSettings.Page.allCases.flatMap { DesktopSettings.sections($0, AppSettings()).flatMap(\.rows).filter { $0.button == nil && $0.buttons == nil }.map(\.id) }

    @Test func everyPageButShortcutsHasRows() {
        for page in DesktopSettings.Page.allCases where page != .shortcuts {
            #expect(!DesktopSettings.sections(page, AppSettings()).flatMap(\.rows).isEmpty)
        }
        #expect(Set(Self.ids).count == Self.ids.count)
    }

    /// Each value a row offers is what it shows once set, and what a saved file brings back.
    @Test(arguments: ids) func setsEveryValue(id: String) throws {
        func row(_ settings: AppSettings) throws -> DesktopSettings.Row {
            try #require(DesktopSettings.Page.allCases.flatMap { DesktopSettings.sections($0, settings).flatMap(\.rows) }.first { $0.id == id })
        }
        let start = try row(AppSettings())
        let values = start.options?.map(\.value) ?? ["on", "off"]
        #expect(values.contains(start.value))
        for value in values {
            let changed = try #require(DesktopSettings.setting(id, to: value, in: AppSettings()))
            #expect(try row(changed).value == value)
            #expect(try row(JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(changed))).value == value)
        }
        #expect(DesktopSettings.setting(id, to: "nonsense", in: AppSettings()) == nil)
    }

    /// MemberCardView.swift's importDetail.
    @Test func yourDataNamesTheBrowsersHere() throws {
        func detail(_ browsers: [String]) throws -> String {
            let section = try #require(DesktopSettings.sections(.general, AppSettings(), browsers: browsers).first { $0.title == "Your data" })
            #expect(section.rows.map(\.button) == ["Import…", "Export…", "Export Data"])
            return section.rows[0].detail
        }
        #expect(try detail(["Zen", "Chrome", "Firefox"]) == "Bring tabs and passwords from Zen, Chrome and more.")
        #expect(try detail([]) == "Bring bookmarks from any browser’s file.")
    }

    /// PrivacyPane.swift: the level only with blocking on, and the lists' row says what is in use.
    @Test func privacyFollowsTheBlocking() throws {
        func rows(_ settings: AppSettings, inUse: (rules: Int, lists: Int)? = nil) -> [DesktopSettings.Row] {
            DesktopSettings.sections(.privacy, settings, listsInUse: inUse).flatMap(\.rows)
        }
        #expect(rows(AppSettings()).map(\.id) == ["blocksAdsAndTrackers", "adBlockingLevel", "blockCookieBanners", "blockLists", "httpsOnly", "clearData"])
        let strict = try #require(DesktopSettings.setting("adBlockingLevel", to: "strict", in: AppSettings()))
        #expect(rows(strict)[1].detail == "Adds EasyList and EasyPrivacy. Catches more, breaks a page now and then.")
        let off = try #require(DesktopSettings.setting("blocksAdsAndTrackers", to: "off", in: strict))
        #expect(!rows(off).contains { $0.id == "adBlockingLevel" } && off.customBlocklists.isEmpty)
        #expect(rows(AppSettings(), inUse: (40_213, 2))[3].detail.hasSuffix(" " + BlockListCount.inUse(rules: 40_213, lists: 2)))
        #expect(DesktopSettings.setting("clearData", to: "on", in: AppSettings()) == nil)
    }

    @Test func refusesARowThereIsNot() { #expect(DesktopSettings.setting("nonsense", to: "on", in: AppSettings()) == nil) }

    private func chord(_ key: String, _ held: KeyChord.Modifiers) -> KeyChord { KeyChord(key: key, modifiers: held.rawValue) }

    @Test func recordsPressesAsTheMacsChords() throws {
        let press = DesktopKeys.Press(key: "j", ctrl: true, shift: true)
        #expect(DesktopKeys.chord(for: press) == chord("j", [.command, .shift]))
        #expect(DesktopKeys.chord(for: .init(key: KeyChord.tab, ctrl: true)) == chord(KeyChord.tab, .control))
        #expect(DesktopKeys.chord(for: .init(key: "j")) == nil)
        // Ctrl+Left moves by words: no chord is that press.
        #expect(DesktopKeys.chord(for: .init(key: KeyChord.left, ctrl: true)) == nil)
        for held in 1..<8 where held & 3 != 0 {
            let press = DesktopKeys.Press(key: "k", ctrl: held & 1 != 0, alt: held & 2 != 0, shift: held & 4 != 0)
            #expect(try DesktopKeys.press(for: #require(DesktopKeys.chord(for: press))) == press)
        }
    }
}
