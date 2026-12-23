import CraCore
import Testing

struct DesktopHomeTests {
    /// A window with no tab has the search in its middle; over a page, Ctrl+T stays Arc's bar.
    @Test func anEmptyWindowHasTheSearchAlone() {
        let fill = { (opens: NewTabOpens, noTab: Bool) in DesktopHome.fill(opens: opens, panes: noTab ? 0 : 1, noTab: noTab, emptyTab: false, inSplit: false) }
        #expect(fill(.commandBar, true) == .search && fill(.commandBar, false) == nil)
        #expect(fill(.homePage, true) == .page && fill(.webPage, true) == nil)
        #expect(DesktopHome.fill(opens: .commandBar, panes: 1, noTab: false, emptyTab: true, inSplit: false) == nil)
        let newTab = { (fill: DesktopHome.Fill?, group: Bool) in DesktopHome.newTab(opens: .commandBar, fill: fill, forGroup: group, standalone: false) }
        #expect(newTab(.search, false) == .barOnHome && newTab(.search, true) == .bar && newTab(nil, false) == .bar)
        #expect(DesktopHome.newTab(opens: .commandBar, fill: .search, forGroup: false, standalone: true) == .barOnHome)
        #expect(DesktopHome.newTab(opens: .homePage, fill: nil, forGroup: false, standalone: false) == .homeTab)
        #expect(DesktopHome.searchAlone(width: 1000, height: 800) == [175, 301, 652, 117])
        #expect(DesktopHome.searchAlone(width: 1000, height: 100)[1] == 8)
    }

    /// A small window's search isn't left under the hidden sidebar that came out.
    @Test func theSearchGoesBesideASidebarOverIt() {
        let room = { (width: Double, right: Bool) in DesktopHome.room(width: width, height: 570, covered: 258, onRight: right) }
        #expect(room(750, false) == (258, 492) && room(750, true) == (0, 492))
        let bar = DesktopHome.searchAlone(width: 492, height: 570)
        #expect(bar[0] >= 0 && bar[0] + bar[2] <= 492)
        // A wide one has it clear of the sidebar as it is, and in too small a one there is no room beside.
        #expect(room(1400, false) == (0, 1400) && room(1400, true) == (0, 1400) && room(500, false) == (0, 500))
        #expect(DesktopHome.room(width: 750, height: 570, covered: 0, onRight: false) == (0, 750))
    }

    /// syncHomePage: dark on a dark appearance whatever the theme, white on Light.
    @Test func thePageDrawsAsTheMacs() {
        let dark = DesktopHome.look(colors: ["#3355AA"], appearanceLight: false, onTab: true)
        #expect(!dark.light && dark.card == "rgb(18 18 18 / 0.5)" && dark.veil == nil && dark.mark.count == 4)
        // Over white, half isn't enough for white text.
        #expect(DesktopHome.look(colors: ["#FFFFFF"], appearanceLight: false, onTab: false).card != "rgb(18 18 18 / 0.5)")
        let light = DesktopHome.look(colors: ["#3355AA"], appearanceLight: true, onTab: true)
        #expect(light.light && light.card.hasPrefix("rgb(255 255 255 / "))
        // A black space keeps a grey mark.
        #expect(DesktopHome.look(colors: ["#000000"], appearanceLight: false, onTab: true).power == "rgb(173 173 173)")
        #expect(DesktopHome.look(colors: ["#FF0000"], appearanceLight: false, onTab: true).power == "rgb(255 64 64)")
        #expect(DesktopHome.look(colors: ["#FF0000", "#000000"], appearanceLight: false, onTab: true).lights == ["rgb(255 64 64)", "rgb(173 173 173)"])
    }

    /// HomeBackgroundView: the picture decides, and its veil.
    @Test func aPictureDecidesTheInk() {
        let sand = DesktopHome.look(colors: ["#000000"], appearanceLight: false, onTab: true, mean: RGB(0.93, 0.86, 0.72))
        #expect(sand.light && sand.veil == "rgb(255 255 255 / 0.15)")
        let dusk = DesktopHome.look(colors: ["#FFFFFF"], appearanceLight: true, onTab: true, mean: RGB(0.2, 0.15, 0.3))
        #expect(!dusk.light && dusk.veil?.hasPrefix("rgb(0 0 0 / ") == true)
    }

    @Test func thePlacesAreRises() {
        let frames = DesktopHome.Frames(width: 1000, height: 800, sites: 3)
        #expect(frames.bar == [175, 281, 652, 117])
        #expect(frames.sites.count == 3 && frames.sites[0] == [366, 432, 84, 86] && frames.sites[1][0] == 458)
        #expect(DesktopHome.Frames(width: 1000, height: 380, sites: 3).sites.isEmpty)
    }

    @Test func theMenuIsTheMacs() {
        var choices = HomePageChoices()
        choices.greeting = true
        let site = { (n: Int) in FrequentSites.Site(host: "\(n).example", url: "https://\(n).example/", title: "\(n)") }
        let rows = DesktopHome.menu(choices, row: .init(pinned: [site(1)]), ownSites: true, isPrivate: false)
        #expect(rows.map(\.title) == ["Greeting", "Sites", "Add Website…", "Sites for This Space Only", "What's New"])
        #expect(rows.map(\.on) == [true, nil, nil, true, true] && rows[2].off == nil && rows[2].indent == true)
        #expect(DesktopHome.menu(choices, row: .init(pinned: (0..<8).map(site)), ownSites: false, isPrivate: false)[2].off == true)
        #expect(DesktopHome.menu(choices, row: .init(), ownSites: false, isPrivate: true).map(\.title) == ["Greeting", "What's New"])
    }

    @Test func theCornerHasTheThemeAndTheBackgrounds() {
        let rows = DesktopHome.corner(nil, isPrivate: false)
        #expect(rows.map(\.title) == ["Edit Theme…", "Background"])
        #expect(rows[1].under?.map { $0.map(\.title) } == [["None"], ["Sand", "Ribbons", "Dusk", "Space Colors"], ["Choose a Picture…"]])
        #expect(rows[1].under?[0][0].on == true)
        let kept = HomeBackground(.dusk, file: HomeBackground.newFileName())
        #expect(DesktopHome.corner(kept, isPrivate: false)[1].under?[1].last?.title == "Your Picture")
        #expect(DesktopHome.corner(kept, isPrivate: false)[1].under?[1].filter { $0.on == true }.map(\.title) == ["Dusk"])
        #expect(DesktopHome.corner(kept, isPrivate: true).isEmpty)
        // The desktop's own picture is the last of them, where it can be read.
        #expect(DesktopHome.corner(nil, isPrivate: false, wallpaper: true)[1].under?[2].map(\.title) == ["Desktop Wallpaper"])
        #expect(DesktopHome.corner(kept, isPrivate: false, wallpaper: true)[1].under?[2].map(\.title) == ["Desktop Wallpaper", "Your Picture"])
        #expect(rows.map(\.symbol) == ["paintbrush.pointed", "photo"])
    }

    /// Every row's action is one, but the picture's, which the interface chooses.
    @Test func everyRowCanBePressed() {
        let kept = HomeBackground(.dusk, file: HomeBackground.newFileName())
        let all = DesktopHome.menu(.init(), row: .init(), ownSites: false, isPrivate: false) + DesktopHome.corner(kept, isPrivate: false)
        for action in all.flatMap({ [$0] + ($0.under ?? []).joined() }).compactMap(\.action) where action != "choosePicture" {
            #expect(DesktopHome.Press(action) != nil, "\(action)")
        }
        for wrong in ["", "toggle", "toggle.tips", "background.paisley", "ownSites.x"] { #expect(DesktopHome.Press(wrong) == nil) }
    }

    @Test func goNamesTheEngine() {
        #expect(DesktopHome.go(searchURL: "https://www.google.com/search?q=a", query: "a", selected: 0) == ("Google", true))
        #expect(DesktopHome.go(searchURL: nil, query: " ", selected: 0) == ("Go", false))
        #expect(DesktopHome.go(searchURL: nil, query: "", selected: 2) == ("Go", true))
    }

    @Test func aShortcutsCaps() {
        #expect(DesktopHome.caps("Ctrl+Shift+T") == ["Ctrl", "Shift", "T"])
        #expect(DesktopHome.caps("Ctrl++") == ["Ctrl", "+"] && DesktopHome.caps("F11") == ["F11"] && DesktopHome.caps("") == [])
    }
}
