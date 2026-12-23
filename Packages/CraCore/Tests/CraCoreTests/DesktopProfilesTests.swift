import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopProfilesTests {
    private static let work = UUID(), home = UUID()
    private static let engines = (choices: [DesktopSettings.Option(value: "g", title: "Google"), .init(value: "d", title: "DuckDuckGo")], value: "d")
    private static func chosen(_ id: UUID?, languages: [String] = [], spelling: Bool = true, hasSpace: Bool = true) -> DesktopProfiles.Chosen {
        .init(id: id, engines: engines, languages: languages, checksSpelling: spelling, hasSpace: hasSpace, folder: URL(fileURLWithPath: "/home/ada/Downloads"))
    }
    private static func row(_ id: String, _ settings: AppSettings, _ chosen: DesktopProfiles.Chosen) throws -> DesktopSettings.Row {
        try #require(DesktopProfiles.sections(settings, chosen).flatMap(\.rows).first { $0.id == id })
    }

    @Test func rowsAreTheMacsInItsOrder() throws {
        let cards = DesktopProfiles.sections(AppSettings(), Self.chosen(nil)).map { $0.rows.map(\.id) }
        #expect(cards == [["searchEngine", "searchSettings", "searchSuggestions"], ["autoArchive", "newDocuments", "downloadLocation", "languages", "spellCheck"]])
        #expect(try Self.row("searchEngine", AppSettings(), Self.chosen(nil)).value == "d")
        #expect(DesktopProfiles.dataPages.map(\.title) == ["Privacy and Security", "Passwords", "Credit Cards", "Notifications", "Clear Browsing Data"])
        #expect(["1 Space", "0 Spaces", "2 Spaces"] == [1, 0, 2].map(DesktopProfiles.count))
    }

    @Test func kagisLinkIsTypedUnseen() {
        #expect(DesktopDialog.kagiLink(nil).look(held: false).secret == true && DesktopDialog.kagiLink(nil).actions.buttons.count == 2)
        let set = DesktopDialog.kagiLink("abcdefgh1234").look(held: false)
        #expect(set.placeholder == "Set (••••1234)" && set.input == "" && set.buttons.contains { $0.n == 2 && $0.title == "Remove" })
        #expect(DesktopDialog.kagiLink("abcdefgh1234").takes(2, input: "", held: false) && !DesktopDialog.kagiLink("abcdefgh1234").takes(0, input: "", held: false))
    }

    /// Every value a row offers is what that profile's row shows once set, and no other's.
    @Test(arguments: ["searchSuggestions", "autoArchive", "newDocuments", "downloadLocation"]) func setsEveryValue(id: String) throws {
        let offered = try Self.row(id, AppSettings(), Self.chosen(Self.work)).options?.map(\.value) ?? ["on", "off"]
        for value in offered where value != "other" {
            let set = try #require(DesktopProfiles.setting(id, to: value, in: AppSettings(), profile: Self.work, others: [Self.work, Self.home]))
            #expect(try Self.row(id, set, Self.chosen(Self.work)).value == value)
            // The suggestions are one switch for all of them.
            if id != "searchSuggestions" { #expect(try Self.row(id, set, Self.chosen(Self.home)) == Self.row(id, AppSettings(), Self.chosen(Self.home))) }
        }
        #expect(DesktopProfiles.setting(id, to: "nonsense", in: AppSettings(), profile: nil, others: []) == nil)
    }

    /// SpaceEngineRows, under the engine.
    @Test(.bug("https://github.com/crabrowser/cra/issues/2481")) func aSpaceThatSearchesElsewhereIsSaid() throws {
        var chosen = Self.chosen(nil)
        let space = UUID()
        chosen.elsewhere = [.init(id: space, space: "Work", engine: "Startpage")]
        let rows = try #require(DesktopProfiles.sections(AppSettings(), chosen).first?.rows)
        #expect(rows.map(\.title).prefix(3) == ["Search engine", "Work searches with Startpage", "Manage search"] && rows[1].button == "Reset")
        #expect(DesktopProfiles.resetsEngine(rows[1].id) == space && DesktopProfiles.resetsEngine("searchEngine") == nil)
    }

    /// Default's timer moves no other's, though they followed it.
    @Test func defaultsTimerIsItsOwn() throws {
        let before = try Self.row("autoArchive", AppSettings(), Self.chosen(Self.work)).value
        let set = try #require(DesktopProfiles.setting("autoArchive", to: "never", in: AppSettings(), profile: nil, others: [Self.work]))
        #expect(try Self.row("autoArchive", set, Self.chosen(nil)).value == "never")
        #expect(try Self.row("autoArchive", set, Self.chosen(Self.work)).value == before && before != "never")
    }

    @Test func whatChromiumKeepsIsSetThere() {
        for id in ["searchEngine", "spellCheck", "languages", "searchSettings"] { #expect(DesktopProfiles.setting(id, to: "on", in: AppSettings(), profile: nil, others: []) == nil) }
        #expect(DesktopProfiles.setting("downloadLocation", to: "other", in: AppSettings(), profile: nil, others: []) == nil, "a folder is still to pick")
    }

    @Test func downloadsGoWhereItWasPicked() {
        let downloads = URL(fileURLWithPath: "/home/ada/Downloads", isDirectory: true)
        var asked = AppSettings()
        asked.setDownloadLocation(.init(askWhereToSave: true), profileID: Self.work)
        let set = DesktopProfiles.saving(in: URL(fileURLWithPath: "/data/work"), downloads: downloads, asked, profile: Self.work)
        #expect(set.downloadLocation(profileID: Self.work) == .init(folder: "/data/work"))
        #expect(set.downloadLocation(profileID: nil) == .init())
        #expect(DesktopProfiles.saving(in: URL(fileURLWithPath: "/home/ada/Downloads"), downloads: downloads, set, profile: Self.work).downloadLocation(profileID: Self.work) == .init(),
                "the user's own folder is no choice: it follows theirs")
    }

    @Test func languagesAndSpellingNeedASpace() throws {
        #expect(try Self.row("languages", AppSettings(), Self.chosen(nil, languages: ["da", "en"])).detail == "Danish, English")
        #expect(try Self.row("languages", AppSettings(), Self.chosen(nil)).detail == "Chromium’s default languages")
        #expect(try Self.row("spellCheck", AppSettings(), Self.chosen(nil, spelling: false)).value == "off")
        for id in ["languages", "spellCheck"] {
            #expect(try Self.row(id, AppSettings(), Self.chosen(nil, hasSpace: false)).busy == true && Self.row(id, AppSettings(), Self.chosen(nil)).busy == nil)
        }
    }

    /// Only the pane's own pages: the interface names one, it doesn't give an address.
    @Test func opensOnlyItsPages() {
        #expect(DesktopProfiles.page("searchSettings") == "chrome://settings/searchEngines" && DesktopProfiles.page("languages") == "chrome://settings/languages")
        #expect(DesktopProfiles.dataPages.allSatisfy { DesktopProfiles.page($0.url) == $0.url })
        #expect(DesktopProfiles.page("chrome://flags") == nil && DesktopProfiles.page("https://example.com") == nil)
    }

    @Test func dialogsSayWhatTheMacsDo() {
        let rename = DesktopDialog.renameProfile("Work"), delete = DesktopDialog.deleteProfile("Work")
        // ProfilesPane.rename's 496 and 0; AppDialog's own otherwise.
        #expect([rename, delete].map { $0.look(held: false).width } == [496, 450] && [rename, delete].map { $0.look(held: false).outset } == [0, 10.5])
        #expect(rename.input == "Work" && rename.takes(0, input: "Office", held: false) && !rename.takes(0, input: " ", held: false))
        #expect(delete.title == "Delete “Work”?" && delete.look(held: false).buttons.contains { $0.title == "Delete Profile" && $0.style == "destructive" })
    }
}
