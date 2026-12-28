import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopSettingsTests {
    private static func rows(_ settings: AppSettings) -> [DesktopSettings.Row] {
        let all: [DesktopSettings.Row] = DesktopSettings.Page.allCases.flatMap { DesktopSettings.sections($0, settings).flatMap(\.rows) }
        return all.flatMap { $0.lines ?? [$0] }
    }
    private static let ids: [String] = rows(AppSettings()).filter { $0.button == nil && $0.buttons == nil }.map(\.id)

    @Test func everyPageOfSwitchesHasRows() {
        for page in DesktopSettings.Page.allCases where ![.shortcuts, .profiles, .extensions, .appIcon, .reports, .agents].contains(page) {
            // Design ▸ Address bar is there with the toolbar.
            #expect(!DesktopSettings.sections(page, DesktopSettings.unfolded(AppSettings())).flatMap(\.rows).isEmpty)
        }
        #expect(Set(Self.ids).count == Self.ids.count)
    }

    /// Each value a row offers is what it shows once set, and what a saved file brings back.
    @Test(arguments: ids) func setsEveryValue(id: String) throws {
        func row(_ settings: AppSettings) throws -> DesktopSettings.Row {
            try #require(Self.rows(settings).first { $0.id == id })
        }
        let start = try row(AppSettings())
        let values = start.options?.map(\.value) ?? start.range.map { $0.map(String.init) + [start.value] } ?? ["on", "off"]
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
            let section = try #require(DesktopSettings.sections(.sync, AppSettings(), browsers: browsers).first { $0.title == "Your data" })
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
        #expect(rows(AppSettings()).map(\.id) == ["blocksAdsAndTrackers", "adBlockingLevel", "blockCookieBanners", "fingerprintingProtection", "blockLists", "httpsOnly", "clearData", "translation"])
        let strict = try #require(DesktopSettings.setting("adBlockingLevel", to: "strict", in: AppSettings()))
        #expect(rows(strict)[1].detail == "Adds EasyList and EasyPrivacy. Catches more, breaks a page now and then.")
        let off = try #require(DesktopSettings.setting("blocksAdsAndTrackers", to: "off", in: strict))
        #expect(!rows(off).contains { $0.id == "adBlockingLevel" } && off.customBlocklists.isEmpty)
        #expect(rows(AppSettings(), inUse: (40_213, 2))[4].detail.hasSuffix(" " + BlockListCount.inUse(rules: 40_213, lists: 2)))
        #expect(DesktopSettings.setting("clearData", to: "on", in: AppSettings()) == nil)
    }

    /// SystemPages.swift's Memory: the time and the level under their switches, and what stays in memory.
    @Test func memoryFollowsItsSwitches() throws {
        func section(_ settings: AppSettings) throws -> DesktopSettings.Section { try #require(DesktopSettings.sections(.environment, settings).first { $0.title == "Memory" }) }
        var settings = AppSettings()
        #expect(try section(settings).rows.map(\.id) == ["tabSleepTimerEnabled", "tabSleepAfter", "tabSleepForMemory", "tabSleepMemoryLevel", "keepActiveSites"])
        #expect(try section(settings).footnote == "Tabs playing sound, recording or holding text you typed stay in memory. So do the 10 tabs you used last, unless the computer is short of memory.")
        #expect(DesktopKeepActive.act(.add("example.com"), in: &settings) == true)
        #expect(try section(settings).rows.last?.detail == "These sites never go to sleep. 1 site listed.")
        #expect(try section(settings).footnote?.hasSuffix(" Sites you keep active are the last to go when the computer is short of memory.") == true)
        settings.tabSleepTimerEnabled = false
        settings.tabSleepForMemory = false
        #expect(try section(settings).rows.map(\.id) == ["tabSleepTimerEnabled", "tabSleepForMemory", "keepActiveSites"])
        #expect(try section(settings).footnote == "Tabs playing sound, recording or holding text you typed stay in memory.")
    }

    @Test func thePlayersColourNeedsThePlayer() {
        var settings = AppSettings()
        func ids() -> [String] { DesktopSettings.sections(.sidebar, settings).last?.title == "Player" ? DesktopSettings.sections(.sidebar, settings).last!.rows.map(\.id) : [] }
        #expect(ids() == ["sidebarPlayer", "nowPlayingTint", "nowPlayingStyle", "nowPlayingArtworkGradient"])
        let gradient = DesktopSettings.sections(.sidebar, settings).last?.rows.last
        #expect(gradient?.title == "Artwork gradient" && gradient?.detail == "The expanded player takes its colours from the album artwork." && gradient?.value == "off")
        #expect(DesktopSettings.setting("nowPlayingArtworkGradient", to: "on", in: settings)?.nowPlayingArtworkGradient == true)
        settings.sidebarPlayer = false
        #expect(ids() == ["sidebarPlayer"])
    }

    /// KeepActiveSitesView: the sites of open tabs no entry covers, those with most tabs first.
    @Test func sitesKeptActive() throws {
        var settings = AppSettings()
        let open = ["https://www.b.example/1", "https://a.example/", "https://b.example/2", "https://c.example/", "chrome://settings"]
        #expect(DesktopKeepActive(settings, addresses: open).open == ["b.example", "a.example", "c.example"])
        #expect(DesktopKeepActive.act(.add(""), in: &settings) == true)
        let id = try #require(DesktopKeepActive(settings, addresses: open).sites.first?.id)
        #expect(DesktopKeepActive.act(.host(id, "*.b.example"), in: &settings) == true)
        #expect(DesktopKeepActive.act(.subdomains(id, false), in: &settings) == true)
        #expect(DesktopKeepActive.act(.add("  "), in: &settings) == true)
        #expect(DesktopKeepActive(settings, addresses: open).open == ["a.example", "c.example"])
        #expect(DesktopKeepActive.act(.close, in: &settings) == true)
        #expect(settings.keepActiveSites.map(\.host) == ["b.example"])
        #expect(DesktopKeepActive.act(.remove(UUID()), in: &settings) == false)
        #expect(DesktopKeepActive.act(.remove(id), in: &settings) == true)
        #expect(settings.keepActiveSites.isEmpty)
    }

    /// SettingsTab's order and names, and its pages down the left of a tab that has them.
    @Test func tabsAreTheMacs() {
        let tabs = DesktopSettings.tabs()
        #expect(tabs.map(\.title) == ["Cra", "General", "Profiles", "Design", "Tabs & Links", "AI", "Shortcuts", "System", "Privacy", "Extensions"])
        #expect(tabs.map { $0.pages.map(\.title) } == [[], [], [], ["Sidebar", "Pages", "App icon", "Command bar"], ["Previews", "Behavior", "New tabs", "Views", "Containers"], ["Agents"], [], ["About", "Environment", "Performance"], [], []])
        #expect(DesktopSettings.tabs(fullName: "Ada Lovelace").first?.title == "Ada")
        #expect(DesktopSettings.tabs(toolbar: true)[3].pages.map(\.title) == ["Address bar", "Sidebar", "Pages", "App icon", "Command bar"])
        #expect(DesktopSettings.Page.allCases.allSatisfy { page in DesktopSettings.tabs(toolbar: true).contains { $0.id == page.tab.rawValue && ($0.first == page || $0.pages.contains { $0.id == page }) } })
    }

    /// GeneralPage.swift.
    @Test func generalTellsOfThisComputer() {
        func rows(_ isDefault: Bool, profile: String? = nil) -> [DesktopSettings.Row] {
            DesktopSettings.sections(.general, AppSettings(), system: .init(isDefaultBrowser: isDefault, opensAtLogin: true, engine: ([.init(value: "g", title: "Google")], "g"), defaultProfile: profile)).flatMap(\.rows)
        }
        #expect(rows(true).map(\.id) == ["addressBarPlacement", "newTabOpens", "defaultBrowser", "searchEngine", "language", "openAtLogin", "restoreWindows", "startOnNewTab"])
        #expect(rows(true)[2].note == "Default" && rows(true)[2].button == nil && rows(false)[2].button == "Make Default")
        #expect(rows(true)[3].detail == "What the command bar searches with." && rows(true, profile: "Home")[3].detail == "What Home searches with. Profiles sets the rest.")
        #expect(rows(true)[5].value == "on")
    }

    /// LanguageMenu.swift (#2539).
    @Test(.bug("https://github.com/crabrowser/cra/issues/2539")) func generalHasCrasLanguage() throws {
        func row(_ chosen: String?, restarts: Bool = false) throws -> DesktopSettings.Row {
            var settings = AppSettings()
            settings.language = chosen
            let system = DesktopSettings.System(isDefaultBrowser: true, opensAtLogin: false, engine: ([], ""), defaultProfile: nil, languages: L10nLanguage.choices(shipped: ["fr"]), restarts: restarts)
            return try #require(DesktopSettings.sections(.general, settings, system: system).flatMap(\.rows).first { $0.id == "language" })
        }
        #expect(try row(nil).value == "" && row("fr").value == "fr" && row("en").value == "en")
        #expect(try row("tr").value == "", "one it doesn't have: the computer's")
        #expect(try row(nil).options?.map(\.title) == ["Same as computer", "English", "Français"])
        #expect(try row("fr").buttons == nil && row("fr", restarts: true).buttons?.map(\.value) == ["restartCra"])
    }

    /// GeneralPage.swift's two rows of pictures, and Web Page's address under its own (#2008).
    @Test func picturesAndTheNewTabsPage() throws {
        let sections = DesktopSettings.sections(.general, AppSettings(), toolbarKeys: "Ctrl+Shift+D")
        #expect(sections.prefix(2).map(\.title) == ["Address bar", "New tab opens"] && sections[0].footnote == "Ctrl+Shift+D switches it too.")
        #expect(sections[0].rows[0].pictures == true && sections[0].rows[0].options?.map(\.detail) == ["At the top of the sidebar", "In a toolbar above the page"])
        #expect(sections[0].rows[0].options?.last?.label == "Toolbar: the address bar in a toolbar above the page")
        #expect(!sections.flatMap(\.rows).contains { $0.id == "newTabPageAddress" })
        #expect(sections[1].rows[0].options?.map(\.title) == ["Command Bar", "Home Page", "Web Page"] && sections[1].footnote == "Right-click the Home Page to add your own sites.")
        let home = try #require(DesktopSettings.setting("newTabOpens", to: "homePage", in: AppSettings()))
        #expect(home.newTabOpens == .homePage && DesktopSettings.sections(.general, home)[1].rows[0].value == "homePage")
        let web = try #require(DesktopSettings.setting("newTabOpens", to: "webPage", in: AppSettings()))
        let address = try #require(DesktopSettings.sections(.general, web)[2].rows.first)
        #expect(address.placeholder == "chrome://newtab/" && address.value.isEmpty)
        #expect(DesktopSettings.setting("newTabPageAddress", to: "example.com", in: web)?.newTabPageAddress == "example.com")
    }

    /// DesignPages.swift and TabsLinksPages.swift: the rows, and the one that hangs on another.
    @Test func designAndTabsHaveTheMacsRows() throws {
        func ids(_ page: DesktopSettings.Page, _ settings: AppSettings = AppSettings()) -> [String] { DesktopSettings.sections(page, settings).flatMap(\.rows).map(\.id) }
        #expect(ids(.sidebar) == ["spaceHeader", "translucentSidebar", "sidebarFollowsPage", "sidebarSide", "floatingSidebarOutline", "libraryClickBesideCloses", "tabSize", "tabColors", "selectedTabGlow", "tabHoverCard", "favoriteLogoOutline", "favoritesPerRow", "stretchLastFavoritesRow", "narrowSidebar",
                                  "folderCards", "showLoadedTabsInClosedFolders", "moreFolderIcons", "sidebarPlayer", "nowPlayingTint", "nowPlayingStyle", "nowPlayingArtworkGradient"])
        let never = try #require(DesktopSettings.setting("spaceHeader", to: "never", in: AppSettings()))
        #expect(!never.showSpaceHeader && SpaceHeaderChoice(never) == .never && DesktopSettings.setting("spaceHeader", to: "sometimes", in: never) == nil)
        let row = try #require(DesktopSettings.sections(.sidebar, AppSettings())[2].rows.first { $0.id == "favoritesPerRow" })
        #expect(row.range == [4, 8] && row.value == "4")
        #expect(DesktopSettings.setting("favoritesPerRow", to: "99", in: AppSettings())?.favoritesPerRow == 8 && DesktopSettings.setting("favoritesPerRow", to: "x", in: AppSettings()) == nil)
        var settings = AppSettings()
        settings.followSidebarOrderOnClose = false
        settings.showToolbar = false
        #expect(!ids(.behavior, settings).contains("sidebarCloseDirection") && ids(.addressBar, settings) == ["editAddressInPlace"])
        settings.followSidebarOrderOnClose = true
        settings.showToolbar = true
        #expect(ids(.behavior, settings).contains("sidebarCloseDirection") && ids(.addressBar, settings) == ["editAddressInPlace", "suggestionsUnderToolbarAddress", "toolbarShowsFullURL"])
        #expect(DesktopSettings.setting("sidebarCloseDirection", to: "above", in: settings)?.sidebarCloseDirection == .above)
    }

    /// DesignPages.swift's Tab size, Page edges, and the menu that takes several ticks.
    @Test func sizesEdgesAndFadesAreSetAsOnTheMac() throws {
        let size = try #require(DesktopSettings.sections(.sidebar, AppSettings()).flatMap(\.rows).first { $0.id == "tabSize" })
        #expect(size.lines?.map(\.title) == ["Height", "Text", "Corners"] && size.lines?.map(\.range) == [[28, 44], [11, 16], [0, 200]])
        #expect(size.lines?.map(\.value) == ["40", "14", "100"] && size.lines?.last?.step == 10 && size.lines?.last?.unit == "%")
        #expect(DesktopSettings.setting("tabHeight", to: "99", in: AppSettings())?.tabHeight == 44)
        func pages(_ settings: AppSettings) -> [String] { DesktopSettings.sections(.pages, settings).flatMap(\.rows).map(\.id) }
        #expect(!pages(AppSettings()).contains("edgeToEdgeRoundedCorners"))
        let edge = try #require(DesktopSettings.setting("pageEdges", to: "0", in: AppSettings()))
        #expect(edge.edgeToEdgeContent && pages(edge).starts(with: ["pageEdges", "edgeToEdgeRoundedCorners"]))
        let back = try #require(DesktopSettings.setting("pageEdges", to: "4", in: edge))
        #expect(!back.edgeToEdgeContent && back.pageMargin == 4)
        #expect(pages(AppSettings()).contains("windowButtons") && DesktopSettings.setting("windowButtons", to: "sidebar", in: AppSettings())?.windowButtons == .sidebar)
        #expect(DesktopSettings.setting("windowButtons", to: "left", in: AppSettings()) == nil)
        // How long a hidden title bar waits, once it hides.
        let hides = try #require(DesktopSettings.setting("windowButtons", to: "hidden", in: AppSettings()))
        #expect(!pages(AppSettings()).contains("titleBarWait") && pages(hides).contains("titleBarWait"))
        #expect(DesktopSettings.setting("titleBarWait", to: "150", in: hides)?.titleBarWait == 150 && DesktopSettings.setting("titleBarWait", to: "9000", in: hides)?.titleBarWait == 500)
        // The toolbar's own, once there is one [SettingsGate.toolbarAutoHide].
        var bar = try #require(DesktopSettings.setting("addressBarPlacement", to: "toolbar", in: AppSettings()))
        #expect(pages(bar).contains("autoHideToolbar") && !pages(bar).contains("revealToolbarAtOnce"))
        bar.autoHideToolbar = true
        #expect(pages(bar).contains("revealToolbarAtOnce"))
        bar.showToolbar = false
        #expect(!pages(bar).contains("autoHideToolbar"))
        let two = try #require(DesktopSettings.setting("fadeUnloadedTabs", to: "favorites,today", in: AppSettings()))
        #expect(two.fadeUnloadedFavorites && two.fadeUnloadedTodayTabs && !two.fadeUnloadedPinnedTabs)
        let row = try #require(DesktopSettings.sections(.behavior, two).flatMap(\.rows).first { $0.id == "fadeUnloadedTabs" })
        #expect(row.value == "favorites,today" && row.ticks == true && row.options?.map(\.title) == ["Off", "Favorites", "Pinned tabs", "Today tabs"])
        #expect(DesktopSettings.setting("fadeUnloadedTabs", to: "favorites,nonsense", in: two) == nil)
    }

    /// PreviewsPage, LinksPane and SettingsTileRow: what a page says first, its boxes to tick, and the coloured tiles.
    @Test func pagesAreIntroducedAsOnTheMac() {
        let views = DesktopSettings.sections(.views, AppSettings()), previews = DesktopSettings.sections(.previews, AppSettings())
        #expect(views.map { $0.intro?.prefix(16) } == ["Little Window is", "Peek is a way to", nil] && views.map(\.title) == ["Little Window", "Peek", "Split View"])
        #expect(previews.count == 1 && previews[0].intro?.hasPrefix("Save a click!") == true && previews[0].checks == true && views.allSatisfy { $0.checks == nil })
        func tiles(_ page: DesktopSettings.Page) -> [String] { DesktopSettings.sections(page, AppSettings()).flatMap(\.rows).compactMap { row in row.tile.map { "\(row.id) \($0.symbol) \($0.colour)" } } }
        #expect(tiles(.environment) == ["soundEffects speaker.wave.2.fill blue", "showLaunchAnimation sparkles blue", "swipeBetweenSpaces hand.draw.fill blue"])
        #expect(tiles(.pages) == ["shareThemeWithWebsites paintpalette.fill purple", "boostsEnabled paintbrush.fill purple"])
        #expect(tiles(.behavior).first == "autoPictureInPicture play.square purple" && tiles(.sidebar).isEmpty)
    }

    /// #2680: off until it is chosen, and not offered where no program places its own window.
    @Test func thePictureWindowTucksAwayWhereWindowsMove() throws {
        func rows(_ settings: AppSettings, _ move: Bool) -> [DesktopSettings.Row] {
            DesktopSettings.sections(.behavior, settings, windowsMove: move).flatMap(\.rows).filter { $0.id == "pictureInPictureTucksAway" }
        }
        #expect(rows(AppSettings(), true).map(\.value) == ["off"] && rows(AppSettings(), false).isEmpty)
        let on = try #require(DesktopSettings.setting("pictureInPictureTucksAway", to: "on", in: AppSettings()))
        #expect(on.pictureInPictureTucksAway && rows(on, true).map(\.value) == ["on"])
    }

    /// #1089's search over these rows; a hidden one lights the one it hangs on.
    @Test func searchFindsTheRowsThereAre() {
        func found(_ query: String, _ settings: AppSettings) -> [DesktopSettings.Found] {
            DesktopSettings.search(query, all: { DesktopSettings.sections($0, DesktopSettings.unfolded(settings)) }, shown: { DesktopSettings.sections($0, settings) })
        }
        var settings = AppSettings()
        settings.peekLinksToOtherSites = false
        settings.showToolbar = false
        let peek = found("peek every", settings)
        #expect(peek.first == .init(tab: "tabs", title: "Peek at links to other sites in every tab", trail: "Tabs & Links ▸ Views ▸ Peek",
                                    detail: "Today’s tabs open other sites’ links in a Peek too.", page: .views, row: "peekLinksToOtherSites"))
        settings.peekLinksToOtherSites = true
        #expect(found("peek every", settings).first?.row == "peekInEveryTab")
        #expect(found("full url", settings).map { [$0.page.rawValue, $0.row ?? ""] } == [["general", "addressBarPlacement"]])
        #expect(found("favourites per", settings).first?.row == "favoritesPerRow")
        #expect(found("reset all", settings).map(\.page) == [.shortcuts])
        #expect(found("", settings).isEmpty && found("bitcoin", settings).isEmpty)
        #expect(found("translucent", settings).first?.row == "translucentSidebar")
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
