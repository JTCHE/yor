import CraCore
import Foundation

/// The home page as the interface draws it (HomePageView, RiseHomeView, MainWindowController+HomePage on the Mac).
struct HomeState: Encodable {
    struct Go: Encodable { var title: String; var on: Bool }
    /// `at`: its place in the card, nil for one that doesn't fit.
    struct Site: Encodable { var host: String; var url: String; var title: String; var at: [Double]? }
    /// The Default Browser bar at the page's foot; `press` and `close` are what its button and its × ask for.
    struct Ask: Encodable { var text: String; var button: String; var press: String; var close: String; var other: String; var otherPress: String }
    struct Tip: Encodable { var keys: [String]; var text: String }
    struct Tab: Encodable { var id: UUID; var title: String; var url: String }
    struct WhatsNew: Encodable { var text: String; var link: String }
    /// `data`: the picture's bytes in base64, only while the interface asks for them.
    struct Background: Encodable { var kind: String; var colors: [String]; var file: String?; var data: String? }
    var look: DesktopHome.Look
    /// The search at rest: x, y, width, height.
    var bar: [Double]
    /// How far in from the card's sides the page is, beside a sidebar over it.
    var beside: [Double]?
    var sites: [Site]
    /// Goes up as the page plays in.
    var plays: Int
    /// The command bar is the page's own search.
    var searching: Bool
    var go: Go
    /// The other tabs, under the search's first button.
    var tabs: [Tab]
    var greeting: String?
    var space: String?
    var whatsNew: WhatsNew?
    var ask: Ask?
    var tip: Tip?
    /// A right-click's rows, and those the corner button has over them.
    var menu: [DesktopHome.Row]
    var corner: [DesktopHome.Row]
    var background: Background?
    /// The search and nothing else (DesktopHome.Fill).
    var alone: Bool?
}

/// The window's home page between two states.
struct HomeTurn {
    /// The New Tab this window made, which closes once left empty.
    var tab: UUID?
    /// The command bar is open on the page's box.
    var searches = false
    var onScreen = false
    /// Its search opens once the window is in use with nothing over the page: once per showing.
    var waits = false
    var shows = 0
    var plays = 0
    /// Where it has played in: a space and its tab.
    var seen: Set<String> = []
    /// The mean colour of what a background draws, by what it was measured on.
    var mean: (of: String, colour: RGB)?
    /// The picture the interface asked for.
    var wants: String?
}

extension Shell {
    var homeShown: Bool { homeFill != nil }

    var homeFill: DesktopHome.Fill? {
        guard little == nil, creation == nil, !store.isLocked(space: store.focusedSpaceID) else { return nil }
        let id = store.selectedTabID, item = id.flatMap(store.item)
        return DesktopHome.fill(opens: store.settings.newTabOpens, panes: id.map { store.paneTabIDs(for: $0).count } ?? 0, noTab: id == nil,
                                emptyTab: item?.isEmptyTab == true, inSplit: id.flatMap(store.splitContaining) != nil)
    }

    /// An incognito or Blank Window: no sites, no theme to edit, no Default Browser bar.
    private var homeIsPrivate: Bool { store.isStandalone(window: window) || store.isIncognito(space: store.focusedSpaceID) }

    private var homeRow: HomeSpaceSites {
        get { HomeSpaceSites.row(own: store.focusedSpace.homeSites, shared: store.settings.homePage) }
        set {
            guard store.focusedSpace.homeSites == nil else { return store.setHomeSites(newValue, forSpace: store.focusedSpaceID) }
            var choices = store.settings.homePage
            choices.pinnedSites = newValue.pinned
            choices.siteOrder = newValue.order
            store.settings.homePage = choices
        }
    }

    private var homeSites: [FrequentSites.Site] {
        guard store.settings.homePage.sites, !homeIsPrivate else { return [] }
        let row = homeRow
        return HomeSites.row(added: row.pinned, order: row.order)
    }

    private var homeColors: [String] { store.focusedSpace.theme.resolved(systemDark: shownDark).colors }

    /// The wallpaper's to the interface, which asks for it by that: another picture has another.
    private var wallpaperName: String? { shared.wallpaper.map { "wallpaper \($0.changed) \($0.path)" } }

    /// What a measure of the background was taken of.
    private func measured(_ background: HomeBackground) -> String { ([background.kind, background.shown == .wallpaper ? wallpaperName ?? "" : background.file ?? ""] + homeColors).joined(separator: " ") }

    var homeState: HomeState? {
        guard let fill = homeFill else { return nil }
        let space = store.focusedSpace, choices = store.settings.homePage, isPrivate = homeIsPrivate, row = homeRow, sites = homeSites
        let background = isPrivate ? nil : space.homeBackground.flatMap { b in b.shown.map { (b, $0) } }
        let mean = background.flatMap { b, _ in home.mean.flatMap { $0.of == measured(b) ? $0.colour : nil } }
        let look = DesktopHome.look(colors: homeColors, appearanceLight: IncognitoLook.cardLight(space.theme.appearance, systemDark: systemDark, forcedDark: forcedDark, incognito: incognito),
                                    onTab: store.selectedTabID != nil, mean: mean)
        let area = paneArea ?? CGSize(width: 1000, height: 700)
        let covered = floatingState == nil ? 0 : sidebarWidth + floatingPlace.margin - store.settings.pageMargin
        let room = DesktopHome.room(width: area.width, height: area.height, covered: covered, onRight: store.settings.sidebarSide == .right)
        let beside = room.width == area.width ? nil : [room.x, area.width - room.x - room.width]
        let frames = DesktopHome.Frames(width: room.width, height: area.height, sites: sites.count)
        func placed(_ frame: [Double]) -> [Double] { [frame[0] + room.x] + frame.dropFirst() }
        let picked = commandBar.result.items.indices.contains(commandBar.selectedIndex) ? commandBar.result.items[commandBar.selectedIndex] : nil
        var searchURL: String?
        if case .search? = picked?.kind { searchURL = picked?.url }
        let searching = home.searches && commandBar.isOpen
        let go = searching ? DesktopHome.go(searchURL: searchURL, query: commandBar.query, selected: commandBar.selectedIndex) : (L10n.tr("Go"), false)
        let now = Date(), version = choices.whatsNew ? HomeWhatsNew.version(updatedTo: shared.updates.updatedTo?.description, choices: choices) : nil
        let ask = homeAsk(choices, isPrivate: isPrivate, now: now)
        let tip = HomeTips.tip(max(0, home.shows - 1)) { id -> [String]? in
            self.offers(id) ? self.shortcut(id).map { DesktopHome.caps($0.display) } : nil
        }
        let others = store.recentTabs(in: store.focusedSpaceID, limit: 13, window: window).filter { $0 != store.selectedTabID }.compactMap { id -> HomeState.Tab? in
            guard let item = store.item(id), !item.isEmptyTab, let tab = item.tab else { return nil }
            return .init(id: id, title: tab.savedTitle.isEmpty ? SuggestionEngine.humanURL(tab.url) : tab.savedTitle, url: tab.url)
        }
        if fill == .search {
            return HomeState(look: DesktopHome.look(colors: homeColors, appearanceLight: IncognitoLook.cardLight(space.theme.appearance, systemDark: systemDark, forcedDark: forcedDark, incognito: incognito), onTab: false),
                             bar: placed(DesktopHome.searchAlone(width: room.width, height: area.height)), beside: beside, sites: [], plays: home.plays, searching: searching, go: .init(title: go.0, on: go.1),
                             tabs: Array(others.prefix(12)), menu: [], corner: [], alone: true)
        }
        let name = [space.emoji, space.title].filter { !$0.isEmpty }.joined(separator: " ")
        return HomeState(look: look, bar: placed(frames.bar), beside: beside, sites: sites.enumerated().map { i, s in
            .init(host: s.host, url: s.url, title: s.title, at: frames.sites.indices.contains(i) ? placed(frames.sites[i]) : nil)
        }, plays: home.plays, searching: searching, go: .init(title: go.0, on: go.1), tabs: Array(others.prefix(12)),
           greeting: choices.greeting ? HomeGreeting.text(hour: Calendar.current.component(.hour, from: now)) : nil, space: choices.greeting && !name.isEmpty ? name : nil,
           whatsNew: version.map { .init(text: HomeWhatsNew.text(version: $0), link: HomeWhatsNew.seeLabel) }, ask: ask,
           // The bar takes the foot while it asks.
           tip: ask == nil ? tip.map { .init(keys: $0.keys, text: $0.text) } : nil,
           menu: DesktopHome.menu(choices, row: row, ownSites: space.homeSites != nil, isPrivate: isPrivate),
           corner: DesktopHome.corner(space.homeBackground, isPrivate: isPrivate, wallpaper: shared.wallpaper != nil),
           background: background.flatMap { b, kind in
               guard kind.isDrawn || kind == .picture || kind == .wallpaper && shared.wallpaper != nil else { return nil }
               let file = kind == .picture ? b.file : kind == .wallpaper ? wallpaperName : nil
               return .init(kind: kind.rawValue, colors: kind == .spaceColors ? homeColors : [], file: file,
                            data: file.flatMap { home.wants == $0 ? (kind == .wallpaper ? shared.wallpaper.flatMap { try? Data(contentsOf: URL(fileURLWithPath: $0.path)) } : HomePictures.data($0))?.base64EncodedString() : nil })
           })
    }

    /// The Default Browser bar, once the engine has said whether Cra is it.
    private func homeAsk(_ choices: HomePageChoices, isPrivate: Bool, now: Date) -> HomeState.Ask? {
        guard !isPrivate, shared.knowsDefaultBrowser else { return nil }
        let trial = choices.defaultBrowserTrial
        let previous = trial?.previousApp.flatMap { id in
            shared.browserNames[id] ?? OtherBrowser.name(of: id).map { shared.browserNames[id] = $0; return $0 }
        }
        switch HomeDefaultBrowser.bar(isDefault: shared.isDefaultBrowser, snoozedUntil: choices.defaultBrowserSnoozedUntil, trial: trial, previousName: previous, now: now) {
        case .none: return nil
        case .ask: return .init(text: HomeDefaultBrowser.askText, button: HomeDefaultBrowser.setLabel, press: "setDefault", close: "dismissDefault",
                                 other: HomeDefaultBrowser.tryLabel, otherPress: "tryDefault")
        case .trialEnded: return .init(text: HomeDefaultBrowser.endedText(previous: previous), button: HomeDefaultBrowser.keepLabel, press: "keepDefault", close: "keepDefault",
                                        other: HomeDefaultBrowser.switchBackLabel(previous: previous), otherPress: "switchBack")
        }
    }

    // MARK: Coming and going

    /// MainWindowController.syncHomePage, before each state is told. `active`: this window is the one in use.
    func settleHome(active: Bool) {
        let selected = store.selectedTabID
        if home.tab == nil, let id = selected, let item = store.item(id),
           HomePage.adoptsRestoredEmptyTab(opens: store.settings.newTabOpens, inSplit: store.splitContaining(id) != nil, lone: true, emptyTab: item.isEmptyTab,
                                           named: item.title?.isEmpty == false, customIcon: item.tab?.customIconKey != nil) { home.tab = id }
        if let id = home.tab {
            let elsewhere = shared.browsers.values.contains { $0 !== self && store.selectedTabID(in: store.focusedSpaceID(window: $0.window), window: $0.window) == id }
            if store.item(id)?.isEmptyTab != true || elsewhere || store.splitContaining(id) != nil { home.tab = nil }
            else if HomePage.closesLeftTab(homeTab: id, selected: selected, stillEmpty: true) {
                home.tab = nil
                close(id)
            }
        }
        guard homeShown else {
            // The page went, and its search with it.
            if home.onScreen, home.searches { commandBar.close() }
            if home.onScreen || home.waits { (home.onScreen, home.waits) = (false, false) }
            return
        }
        homeCame()
        let covered = commandBar.isOpen || asking != nil || sheetOpen || makingSpace || themeEditor != nil || renaming != nil
            || switcher != nil || library.page != nil || profileDialog != nil || siteControls || keyRing != nil
        if home.waits, active, !covered { openBar(.newTab, fromHome: true) }
    }

    /// It comes on screen: it plays in the first time on its tab.
    private func homeCame() {
        guard !home.onScreen else { return }
        home.onScreen = true
        home.waits = true
        home.shows += 1
        shared.lookForWallpaper(screen: screen?.size ?? CGSize(width: 1920, height: 1080))
        if home.seen.insert("\(store.focusedSpaceID)|\(store.selectedTabID?.uuidString ?? "none")").inserted { home.plays += 1 }
        if !shared.knowsDefaultBrowser { shared.tellEngine("defaultBrowser") }
    }

    /// openBar's part for the page: a New Tab for it when it isn't on screen, and whether the bar opens on its box.
    func homeTakes(_ mode: CommandBarMode, group: UUID?, fromHome: Bool) -> Bool {
        // The bar alone, as HomePage.newTab's `locked` has it.
        guard !store.isLocked(space: store.focusedSpaceID) else { return false }
        let newTab = DesktopHome.newTab(opens: store.settings.newTabOpens, fill: homeFill, forGroup: group != nil, standalone: store.isStandalone(window: window))
        if mode == .newTab, newTab == .homeTab {
            commandBar.close()
            leaveLibrary()
            home.tab = store.createTab(url: "", window: window, fresh: true).id
        }
        guard homeShown, !(mode == .newTab && !fromHome && newTab == .bar) else { return false }
        homeCame()
        home.waits = false
        if mode == .newTab, !fromHome { home.plays += 1 }
        return true
    }

    /// The bar closed (homeBarClosed): Escape with nothing typed on the New Tab closes the tab.
    func homeBarClosed() {
        guard home.searches else { return }
        home.searches = false
        guard commandBar.closingByEscape, let id = home.tab, store.selectedTabID == id, store.item(id)?.isEmptyTab == true,
              HomePage.escapeClosesTab(onHomeTab: true, typed: commandBar.query) else { return }
        home.tab = nil
        close(id)
    }

    // MARK: Presses

    func run(home command: ShellCommand) -> Bool {
        guard homeShown, let what = command.title else { return false }
        let site = command.url.flatMap { host in homeSites.first { $0.host == host } }
        switch what {
        case "search": if !home.searches { openBar(.newTab, fromHome: true) }
        case "type":
            guard let text = command.name, !text.isEmpty else { return false }
            if !home.searches { openBar(.newTab, fromHome: true) }
            commandBar.typeIn(text)
        case "tab":
            guard let id = command.id, store.item(id)?.isTab == true else { return false }
            commandBar.close()
            store.selectTab(id)
        case "site":
            guard let site else { return false }
            open(site: site, behind: command.on == true)
        case "copySite":
            guard let site else { return false }
            order("copy", text: CleanURL.withoutTrackers(site.url))
        case "act":
            guard let press = command.url.flatMap(DesktopHome.Press.init) else { return false }
            return act(press)
        case "editSite":
            guard let site else { return false }
            return ask(.editWebsite(name: site.title, url: site.url)) { [weak self] n, name in if n == 0 { self?.edit(site, name: name) } }
        case "removeSite":
            guard let site else { return false }
            let left = HomeSites.remove(site, pinned: homeRow.pinned, hidden: store.settings.homeHiddenSites)
            homeRow.pinned = left.pinned
            store.settings.homeHiddenSites = left.hidden
        case "moveSite":
            guard let site, let step = command.n, let order = HomeSites.move(site.host, by: step, in: homeSites.map(\.host)) else { return false }
            homeRow.order = order
        case "reorder":
            let hosts = command.url?.split(separator: ",").map(String.init) ?? []
            guard Set(hosts) == Set(homeSites.map(\.host)), hosts.count == homeSites.count else { return false }
            homeRow.order = hosts
        case "openFile":
            commandBar.close()
            (picksList, picksPlugin) = (false, false)
            order("pickFile")
        case "whatsNew": store.createTab(url: shared.updates.notes)
        case "dismissWhatsNew": store.settings.homePage.whatsNewDismissed = HomeWhatsNew.version(updatedTo: shared.updates.updatedTo?.description, choices: store.settings.homePage)
        case "setDefault":
            commandBar.close()
            shared.homeSetsDefault = true
            shared.tellEngine("defaultBrowser", n: 1)
        case "dismissDefault":
            store.settings.homePage.defaultBrowserSnoozedUntil = HomeDefaultBrowser.snooze(from: Date())
            store.settings.homePage.defaultBrowserTrial = nil
        case "tryDefault": tryAsDefault()
        case "switchBack": switchBack()
        case "keepDefault": store.settings.homePage.defaultBrowserTrial = nil
        // The background as drawn: its mean, each channel 0...1.
        case "mean":
            guard let r = command.x, let g = command.y, let b = command.width, let background = store.focusedSpace.homeBackground else { return false }
            home.mean = (measured(background), RGB(r, g, b))
        case "wantPicture": home.wants = store.focusedSpace.homeBackground?.shown == .wallpaper ? wallpaperName : store.focusedSpace.homeBackground?.file
        case "havePicture": home.wants = nil
        // Choose a Picture…: a JPEG in base64, made by the interface.
        case "picture":
            guard !homeIsPrivate, let file = command.path.flatMap({ Data(base64Encoded: $0) }).flatMap(HomePictures.keep) else { return false }
            store.setHomeBackground(HomeBackground.choosingPicture(file, over: store.focusedSpace.homeBackground).background, forSpace: store.focusedSpaceID)
            HomePictures.removeUnused(spaces: store.orderedSpaces)
        default: return false
        }
        return true
    }

    private func act(_ press: DesktopHome.Press) -> Bool {
        switch press {
        case .toggle(let extra): store.settings.homePage.set(extra, !store.settings.homePage.shows(extra))
        case .addWebsite:
            guard !homeIsPrivate, homeRow.pinned.count < FrequentSites.limit else { return false }
            return ask(.addWebsite) { [weak self] n, name in if n == 0 { self?.addSite(name: name) } }
        case .ownSites:
            guard !homeIsPrivate else { return false }
            store.setHomeSites(HomeSpaceSites.toggled(store.focusedSpace.homeSites, shared: store.settings.homePage), forSpace: store.focusedSpaceID)
        case .editTheme:
            guard !homeIsPrivate else { return false }
            commandBar.close()
            openTheme(of: store.focusedSpace)
        case .background(let kind):
            guard !homeIsPrivate, kind != .wallpaper || shared.wallpaper != nil else { return false }
            store.setHomeBackground(HomeBackground.choosing(kind, over: store.focusedSpace.homeBackground), forSpace: store.focusedSpaceID)
        }
        return true
    }

    private func addSite(name: String) {
        guard let site = HomePage.site(typed: dialogAddress, name: name), homeRow.canAdd(site) else { return }
        homeRow.add(site)
        // The row turns on to show it.
        store.settings.homePage.sites = true
        store.settings.homeHiddenSites.removeAll { $0 == site.host }
    }

    private func edit(_ old: FrequentSites.Site, name: String) {
        guard let site = HomePage.site(typed: dialogAddress, name: name) else { return }
        let edited = HomeSites.edit(old, to: site, row: homeSites.map(\.host), pinned: homeRow.pinned, hidden: store.settings.homeHiddenSites)
        homeRow = HomeSpaceSites(pinned: edited.pinned, order: edited.order)
        store.settings.homeHiddenSites = edited.hidden
    }

    /// openHomeSite: in the New Tab on screen, else in a new tab.
    private func open(site: FrequentSites.Site, behind: Bool) {
        if behind {
            let tab = store.createTab(url: site.url, select: false, window: window, fresh: true)
            return order("load", id: tab.id)
        }
        commandBar.close()
        fill(with: site.url)
    }

    private func fill(with url: String) {
        if let id = store.selectedTabID, store.item(id)?.isEmptyTab == true {
            home.tab = nil
            return load(url, in: id)
        }
        store.createTab(url: url, window: window, fresh: true)
    }

    /// onOpenFile's panel, answered: the page may have gone since.
    func picked(file path: String?) -> Bool {
        guard little == nil, let path, HostPath.isAbsolute(path) else { return false }
        if picksPlugin {
            add(plugin: path)
            return true
        }
        if picksList {
            picksList = false
            var add = ShellCommand(do: .blockLists)
            (add.title, add.path) = ("picked", path)
            return showsBlockLists && run(blockLists: add)
        }
        fill(with: URL(fileURLWithPath: path, isDirectory: false).absoluteString)
        return true
    }
}

/// HomeBackgroundFiles: the person's pictures in the data folder. The interface makes them JPEGs of the size a copy has.
enum HomePictures {
    private static var folder: URL { AppPaths.supportDir.appendingPathComponent(HomeBackground.folder, isDirectory: true) }

    static func data(_ name: String) -> Data? {
        HomeBackground.isStoredName(name) ? try? Data(contentsOf: folder.appendingPathComponent(name)) : nil
    }

    static func keep(_ picture: Data) -> String? {
        guard picture.starts(with: [0xFF, 0xD8, 0xFF]) else { return nil }
        let name = HomeBackground.newFileName()
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try picture.write(to: folder.appendingPathComponent(name), options: .atomic)
            return name
        } catch { return nil }
    }

    static func removeUnused(spaces: [Space]) {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in HomeBackground.unusedFiles(names, spaces: spaces) { try? FileManager.default.removeItem(at: folder.appendingPathComponent(name)) }
    }
}
