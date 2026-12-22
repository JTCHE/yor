import Foundation

/// Settings on Windows and Linux: the Mac's pages, names and words (UI/Settings), as data the interface draws. Only what
/// the desktop app does is listed: a switch with no effect would be a lie.
public enum DesktopSettings {
    public enum Page: String, CaseIterable, Codable, Sendable {
        case sync, general, profiles, addressBar, sidebar, pages, commandBar, behavior, newTabs, views, shortcuts, about, environment, privacy

        /// The tab it is, or is listed in.
        public var tab: SettingsTab {
            switch self {
            case .sync: .sync
            case .general: .general
            case .profiles: .profiles
            case .addressBar, .sidebar, .pages, .commandBar: .design
            case .behavior, .newTabs, .views: .tabs
            case .shortcuts: .shortcuts
            case .about, .environment: .system
            case .privacy: .privacy
            }
        }

        public var title: String {
            switch self {
            case .sync, .general, .profiles: tab.title
            case .addressBar, .sidebar, .pages, .about, .environment, .commandBar, .behavior, .newTabs, .views: listed?.title ?? tab.title
            case .privacy, .shortcuts: tab.title
            }
        }

        /// The Mac's page of that name, for one listed in a tab.
        public var listed: SettingsPage? { SettingsPage(rawValue: rawValue) }
    }

    /// The tabs there are, in the Mac's order, each with its pages down the left; a tab that is one page lists none.
    public struct Tab: Encodable, Equatable, Sendable {
        public struct Listed: Encodable, Equatable, Sendable { public var id: Page; public var title: String }
        /// SettingsTab's name.
        public var id: String
        public var title: String
        public var pages: [Listed]
        /// What a press on the tab opens.
        public var first: Page
    }
    /// `toolbar`: the address is in one. Design ▸ Address bar has nothing without.
    public static func tabs(fullName: String = "", toolbar: Bool = false) -> [Tab] {
        SettingsTab.allCases.compactMap { tab in
            let pages = Page.allCases.filter { $0.tab == tab && ($0 != .addressBar || toolbar) }
            return pages.first.map { .init(id: tab.rawValue, title: tab.title(fullName: fullName), pages: tab.pages.isEmpty ? [] : pages.map { .init(id: $0, title: $0.title) }, first: $0) }
        }
    }

    /// What General tells of this computer and Default's engine.
    public struct System: Sendable {
        public var isDefaultBrowser: Bool
        public var opensAtLogin: Bool
        public var engine: (choices: [Option], value: String)
        /// Default's name, when there are other profiles.
        public var defaultProfile: String?
        public init(isDefaultBrowser: Bool, opensAtLogin: Bool, engine: (choices: [Option], value: String), defaultProfile: String?) {
            (self.isDefaultBrowser, self.opensAtLogin, self.engine, self.defaultProfile) = (isDefaultBrowser, opensAtLogin, engine, defaultProfile)
        }
    }

    /// What About says of updates. No `version`: a build that has none.
    public struct Updates: Sendable {
        public var version: DesktopVersion?
        public var mode: DesktopUpdate.Mode
        /// DesktopUpdate.lastCheck.
        public var checked: String
        public init(version: DesktopVersion?, mode: DesktopUpdate.Mode, checked: String) { (self.version, self.mode, self.checked) = (version, mode, checked) }
    }

    public struct Option: Codable, Equatable, Sendable {
        public var value: String
        public var title: String
        /// A line over it.
        public var rule: Bool?
        /// Under a picture's name, and what a screen reader says of it.
        public var detail: String?
        public var label: String?
        public init(value: String, title: String, rule: Bool? = nil, detail: String? = nil, label: String? = nil) {
            (self.value, self.title, self.rule, self.detail, self.label) = (value, title, rule, detail, label)
        }
    }

    /// A switch, a menu when it has options, or a button. `value` is "on", "off" or the chosen option's.
    public struct Row: Codable, Equatable, Sendable {
        public var id: String
        public var title: String
        public var detail: String
        public var value: String
        public var options: [Option]?
        public var button: String?
        /// Several, each with what it sends.
        public var buttons: [Option]?
        /// It takes no change or press for now.
        public var busy: Bool?
        /// At the end of a row that only tells something; `failed`: in red.
        public var note: String?
        public var failed: Bool?
        /// Its options are pictures beside each other (PictureChoiceTile).
        public var pictures: Bool?
        /// A field to type in, and what it shows empty.
        public var placeholder: String?
        /// A slider's ends.
        public var range: [Int]?
    }

    public struct Section: Codable, Equatable, Sendable {
        public var title: String?
        public var rows: [Row]
        /// Under the card.
        public var footnote: String?
        /// Buttons of their own under it, each with what it sends.
        public var buttons: [Option]?
    }

    /// `listsInUse`: the block lists' rules and how many lists they come from. `browsers`: those on this computer to import from.
    public static func sections(_ page: Page, _ settings: AppSettings,
                                listsInUse: (rules: Int, lists: Int)? = nil, toolbarKeys: String? = nil, system: System? = nil, browsers: [String] = [], sync: DesktopSync? = nil, updates: Updates? = nil, home: String = NSHomeDirectory(), now: Date = Date()) -> [Section] {
        layout(page).compactMap { title, ids in
            if ids == ["sync"] { return (sync ?? DesktopSync()).section(home: home, now: now) }
            if title == "Updates", updates == nil { return nil }
            if ids == ["newTabPageAddress"], settings.newTabOpens != .webPage { return nil }
            return Section(title: title, rows: ids.compactMap { id in
                // General's, of this computer (GeneralPage.swift).
                switch id {
                case "defaultBrowser":
                    return system.map { system in
                        system.isDefaultBrowser
                            ? Row(id: id, title: "Default browser", detail: "Links you click in other apps open in Cra.", value: "", note: "Default")
                            : Row(id: id, title: "Default browser", detail: "Links you click in other apps open in another browser. Cra works best as your default browser.", value: "", button: "Make Default")
                    }
                case "searchEngine":
                    return system.map { Row(id: id, title: "Search engine", detail: $0.defaultProfile.map { "What \($0) searches with. Profiles sets the rest." } ?? "What the command bar searches with.",
                                            value: $0.engine.value, options: $0.engine.choices) }
                case "openAtLogin":
                    return system.map { Row(id: id, title: "Open Cra at login", detail: "Cra opens by itself when you log in to your computer.", value: $0.opensAtLogin ? "on" : "off") }
                case "updates":
                    return updates.map { Row(id: id, title: "Update Cra", detail: $0.mode.detail, value: $0.mode.rawValue, options: DesktopUpdate.Mode.allCases.map { .init(value: $0.rawValue, title: $0.title) }) }
                case "checkForUpdates":
                    return updates.map { Row(id: id, title: $0.version.map { "Cra \($0)" } ?? "Cra", detail: $0.checked, value: "", button: "Check for Updates…", busy: $0.version == nil ? true : nil) }
                default: break
                }
                if id == "blockLists" {
                    return Row(id: id, title: "Block lists", detail: "Pick lists one by one, add a list by its address or write your own filters."
                                   + (listsInUse.map { " " + BlockListCount.inUse(rules: $0.rules, lists: $0.lists) } ?? ""), value: "", button: "Advanced…")
                }
                // "Your data" (MemberCardView.swift).
                switch id {
                case "importData":
                    return Row(id: id, title: "Import from another browser",
                               detail: browsers.isEmpty ? "Bring bookmarks from any browser’s file."
                                   : "Bring tabs and passwords from \(browsers.prefix(2).joined(separator: ", ")) and more.", value: "", button: "Import…")
                case "exportSpaces":
                    return Row(id: id, title: "Export spaces and pinned tabs", detail: "Save favorites and pinned tabs as a bookmarks file.", value: "", button: "Export…")
                case "exportData":
                    return Row(id: id, title: "Export spaces and tabs as text", detail: "Save every space and its tabs as Markdown.", value: "", button: "Export Data")
                default: break
                }
                if id == "routes" {
                    return Row(id: id, title: "Choose where links open inside Cra.", detail: "Send links from other apps to the space you choose, by what their address contains."
                                   + (settings.linkRoutes.isEmpty ? "" : settings.linkRoutes.count == 1 ? " 1 route set." : " \(settings.linkRoutes.count) routes set."), value: "", button: "Air Traffic Control…")
                }
                if id == "quickActions" {
                    return Row(id: id, title: "Quick Actions", detail: "Aliases that open URLs or run JavaScript from the command bar.", value: "", button: "Edit…")
                }
                if id == "linkHandlers" {
                    return Row(id: id, title: "Websites that open links", detail: "Sites like Gmail that open email links instead of an app.", value: "", button: "Websites…")
                }
                if id == "clearData" {
                    return Row(id: id, title: "Clear browsing data", detail: "Delete history, cookies and cache.", value: "", button: "Clear…")
                }
                if id == "autoPictureInPictureOnSpaceSwitch", !settings.autoPictureInPicture { return nil }
                if id == "adBlockingLevel", !settings.blocksAdsAndTrackers { return nil }
                if id == "nowPlayingTint", !SettingsGate.playerTint.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "tabSleepAfter", !settings.tabSleepTimerEnabled { return nil }
                if id == "tabSleepMemoryLevel", !settings.tabSleepForMemory { return nil }
                if id == "keepActiveSites" {
                    let n = settings.keepActiveSites.count
                    return Row(id: id, title: "Always keep these sites active", detail: "These sites never go to sleep." + (n == 0 ? "" : n == 1 ? " 1 site listed." : " \(n) sites listed."),
                               value: "", button: "Sites…")
                }
                if id == "sidebarCloseDirection", !settings.followSidebarOrderOnClose { return nil }
                if id == "toolbarShowsFullURL", !SettingsGate.toolbarFullURL.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "suggestionsUnderToolbarAddress", !SettingsGate.toolbarSuggestions.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "peekInEveryTab", !SettingsGate.peekInEveryTab.isOpen(SettingsGate.State(settings: settings)) { return nil }
                return control(id)?.row(id, settings)
            }, footnote: ids == ["addressBarPlacement"] ? toolbarKeys.map { "\($0) switches it too." }
                : ids == ["newTabOpens"] && settings.newTabOpens != .webPage ? "Right-click the Home Page to add your own sites."
                : title == "Memory" ? sleepNote(settings) : nil,
               buttons: page == .about ? [Option(value: "moreSettings", title: "More Settings…")] : nil)
        }
    }

    /// SystemEnvironmentPage.tabSleepNote.
    private static func sleepNote(_ s: AppSettings) -> String {
        var note = "Tabs playing sound, recording or holding text you typed stay in memory."
        if s.tabSleepTimerEnabled, TabSleepPolicy.timer(s.tabSleepAfter).keepsRecentTabs {
            note += s.tabSleepForMemory ? " So do the 10 tabs you used last, unless the computer is short of memory." : " So do the 10 tabs you used last."
        }
        if !s.keepActiveSites.isEmpty, s.tabSleepForMemory { note += " Sites you keep active are the last to go when the computer is short of memory." }
        return note
    }

    /// `settings` with `value` in the row `id`; nil for a row or a value there isn't.
    public static func setting(_ id: String, to value: String, in settings: AppSettings) -> AppSettings? {
        guard let control = control(id) else { return nil }
        var out = settings
        return control.write(&out, value) ? out : nil
    }

    private static func layout(_ page: Page) -> [(String?, [String])] {
        switch page {
        case .sync: [("Sync", ["sync"]), ("Your data", ["importData", "exportSpaces", "exportData"])]
        case .general: [("Address bar", ["addressBarPlacement"]), ("New tab opens", ["newTabOpens"]), (nil, ["newTabPageAddress"]),
                         ("Browsing", ["defaultBrowser", "searchEngine"]), ("When Cra opens", ["openAtLogin", "restoreWindows", "startOnNewTab"])]
        case .about: [("Updates", ["updates", "checkForUpdates"]), ("Opening and quitting", ["warnBeforeQuitting"])]
        // Without what has no effect here: the sounds, the trackpad's, the engine's and the window's shadow (Power).
        case .environment: [("Memory", ["tabSleepTimerEnabled", "tabSleepAfter", "tabSleepForMemory", "tabSleepMemoryLevel", "keepActiveSites"])]
        case .pages: [(nil, ["boostsEnabled"])]
        case .addressBar: [(nil, ["editAddressInPlace", "suggestionsUnderToolbarAddress", "toolbarShowsFullURL"])]
        case .sidebar: [(nil, ["spaceHeader", "floatingSidebarOutline", "revealHiddenSidebarAtOnce", "libraryClickBesideCloses", "sidebarPlayer", "nowPlayingTint"]), ("Favorites", ["favoritesPerRow", "stretchLastFavoritesRow"]),
                        ("Folders", ["folderCards", "showLoadedTabsInClosedFolders"]), ("Tabs", ["tabColors", "tabHoverCard", "swipeBetweenSpaces"])]
        case .commandBar: [(nil, ["commandBarRecentRows", "commandBarRows", "commandBarCurrentSpaceOnly"]), (nil, ["quickActions"])]
        case .behavior: [(nil, ["reuseExistingTabs", "sharedFavorites", "autoArchiveToast", "followSidebarOrderOnClose", "sidebarCloseDirection", "reopenClosedTabCurrentSpaceOnly", "reopenClosedTabKeepsSelection",
                                "recentTabsInCurrentSpace", "resetPinnedTabsOnLaunch", "loadPinnedTabsOnLaunch", "renamedPinnedTabsShowPage"]),
                         ("Links", ["routes", "linkHandlers"]),
                         ("Videos", ["autoPictureInPicture", "autoPictureInPictureOnSpaceSwitch"])]
        case .newTabs: [(nil, ["newTabsAtTop", "newFoldersAtTop", "newTabButtonAtTop", "backgroundTabsBelowCurrent", "groupCommandClickedLinks", "optionShiftClickOpensTabInGroup", "linksStayInPinnedFolders"])]
        case .views: [("Little Window", ["littleWindowOnOptionCommandClick", "openExternalLinksInLittleWindow", "littleWindowArchiveAfter"]),
                      ("Peek", ["peekOnShiftClick", "peekLinksToOtherSites", "peekInEveryTab", "peekExpandInSourceTab", "peekClosesOnBack"]),
                      ("Split View", ["splitMiddleClickAddsPane", "splitMorePanes", "splitGrid", "splitStacks"])]
        case .privacy: [("Content blocking", ["blocksAdsAndTrackers", "adBlockingLevel", "blockCookieBanners", "fingerprintingProtection", "blockLists"]),
                        ("Connection security", ["httpsOnly"]), ("Data", ["clearData"])]
        // DesktopProfiles has its cards.
        case .profiles, .shortcuts: []
        }
    }

    private struct Control {
        var title: String
        var detail: String
        var options: [Option]?
        var read: (AppSettings) -> String
        /// A detail that depends on the value.
        var explain: ((AppSettings) -> String)?
        var write: (inout AppSettings, String) -> Bool
        var placeholder: String?
        var range: [Int]?

        func row(_ id: String, _ settings: AppSettings) -> Row {
            Row(id: id, title: title, detail: explain?(settings) ?? detail, value: read(settings), options: options,
                pictures: options?.contains { $0.detail != nil } == true ? true : nil, placeholder: placeholder, range: range)
        }

        static func toggle(_ title: String, _ detail: String, _ path: WritableKeyPath<AppSettings, Bool>) -> Control {
            Control(title: title, detail: detail, read: { $0[keyPath: path] ? "on" : "off" }) { settings, value in
                guard value == "on" || value == "off" else { return false }
                settings[keyPath: path] = value == "on"
                return true
            }
        }

        static func menu(_ title: String, _ detail: String, _ options: [Option], _ read: @escaping (AppSettings) -> String,
                         _ write: @escaping (inout AppSettings, String) -> Void) -> Control {
            Control(title: title, detail: detail, options: options, read: read) { settings, value in
                guard options.contains(where: { $0.value == value }) else { return false }
                write(&settings, value)
                return true
            }
        }
    }

    private static func numbers(_ choices: [Int]) -> [Option] { choices.map { Option(value: String($0), title: String($0)) } }

    private static func control(_ id: String) -> Control? {
        switch id {
        case "commandBarRecentRows":
            .menu("Recent tabs", "Recent tabs listed before you type.", numbers(CommandBarRowWindow.recentRowChoices) + [Option(value: "0", title: "None")],
                  { String($0.commandBarRecentRows) }) { $0.commandBarRecentRows = Int($1) ?? $0.commandBarRecentRows }
        case "commandBarRows":
            .menu("Results", "Results listed as you type.", numbers(CommandBarRowWindow.rowChoices),
                  { String($0.commandBarRows) }) { $0.commandBarRows = Int($1) ?? $0.commandBarRows }
        case "commandBarCurrentSpaceOnly": .toggle("Only this space’s tabs", "Find open tabs in this space only.", \.commandBarCurrentSpaceOnly)
        case "boostsEnabled": .toggle("Enable Boosts on websites you visit", "", \.boostsEnabled)
        case "editAddressInPlace": .toggle("Edit the address in place", "Click the address to edit it in place. Ctrl+L still opens the command bar.", \.editAddressInPlace)
        case "suggestionsUnderToolbarAddress":
            .toggle("Show suggestions under the toolbar’s address", "Click the toolbar’s address or press Ctrl+L to edit it in place, with suggestions below.", \.suggestionsUnderToolbarAddress)
        case "toolbarShowsFullURL": .toggle("Show full URL", "The toolbar shows the whole address, not only the site.", \.toolbarShowsFullURL)
        case "spaceHeader":
            .menu("Space header", "When the space’s name shows above your tabs.", SpaceHeaderChoice.allCases.map { .init(value: $0.rawValue, title: $0.title) },
                  { SpaceHeaderChoice($0).rawValue }) { settings, value in SpaceHeaderChoice(rawValue: value).map { settings = $0.applied(to: settings) } }
        case "floatingSidebarOutline": .toggle("Floating sidebar outline", "A thin white edge on the floating sidebar in dark mode.", \.floatingSidebarOutline)
        case "revealHiddenSidebarAtOnce":
            .toggle("Show the hidden sidebar without waiting", "The hidden sidebar slides out without Arc’s short pause.", \.revealHiddenSidebarAtOnce)
        case "libraryClickBesideCloses": .toggle("Click beside the Library closes it", "Clicking the page beside the open Library closes it.", \.libraryClickBesideCloses)
        case "sidebarPlayer": .toggle("Sidebar player", "Shows what other tabs are playing at the bottom of the sidebar.", \.sidebarPlayer)
        case "nowPlayingTint":
            Control(title: "Player in the space’s colour", detail: "The player takes your space’s colour.", read: { $0.nowPlayingTint == .theme ? "on" : "off" }) { settings, value in
                guard value == "on" || value == "off" else { return false }
                settings.nowPlayingTint = value == "on" ? .theme : .arc
                return true
            }
        // SystemPages.swift's Memory.
        case "tabSleepTimerEnabled":
            .toggle("Free memory from unused tabs", "Unused tabs are freed from memory and reload when opened.", \.tabSleepTimerEnabled)
        case "tabSleepAfter":
            .menu("After", "", TabSleepThreshold.allCases.map { .init(value: "\($0.rawValue)", title: $0.label) }, { "\($0.tabSleepAfter.rawValue)" }) { settings, value in
                TabSleepThreshold.allCases.first { "\($0.rawValue)" == value }.map { settings.tabSleepAfter = $0 }
            }
        case "tabSleepForMemory":
            .toggle("Free memory when the computer runs short", "When memory runs short, the longest-hidden tabs are freed.", \.tabSleepForMemory)
        case "tabSleepMemoryLevel":
            .menu("When", "", TabSleepMemoryLevel.allCases.map { .init(value: $0.rawValue, title: $0.label) }, { $0.tabSleepMemoryLevel.rawValue }) { settings, value in
                TabSleepMemoryLevel(rawValue: value).map { settings.tabSleepMemoryLevel = $0 }
            }
        case "favoritesPerRow":
            Control(title: "Favorites per row", detail: "How many favorites sit side by side.", read: { String(FavoritesLayout.clampedPerRow($0.favoritesPerRow)) }, write: { settings, value in
                guard let n = Int(value) else { return false }
                settings.favoritesPerRow = FavoritesLayout.clampedPerRow(n)
                return true
            }, range: [FavoritesLayout.perRowRange.lowerBound, FavoritesLayout.perRowRange.upperBound])
        case "stretchLastFavoritesRow": .toggle("Stretch the last row of favorites", "A short last row of favorites fills the width.", \.stretchLastFavoritesRow)
        case "tabHoverCard": .toggle("Tab card on hover", "Hover a tab for a card with its name and quick actions.", \.tabHoverCard)
        case "tabColors": .toggle("Tab colors", "Right-click a tab ▸ Tab Color tints its row.", \.tabColors)
        case "swipeBetweenSpaces": .toggle("Swipe between spaces in the sidebar", "Two fingers across the sidebar go from space to space.", \.swipeBetweenSpaces)
        case "folderCards": .toggle("Open folders on cards", "An open folder sits on a colored card, as in Dia.", \.folderCards)
        case "showLoadedTabsInClosedFolders": .toggle("Show loaded tabs in closed folders", "A closed folder keeps its loaded tabs in sight.", \.showLoadedTabsInClosedFolders)
        // The shell moves the favorites as it turns (SidebarStore.setFavoritesShared).
        case "sharedFavorites": .toggle("Share Favorites across Spaces", "Spaces on the same profile share their Favorites.", \.sharedFavorites)
        case "autoArchiveToast": .toggle("Show a toast when tabs are archived", "A toast says how many tabs were archived.", \.autoArchiveToast)
        case "sidebarCloseDirection":
            .menu("Prefer the tab", "", [.init(value: CloseSuccessor.Direction.above.rawValue, title: "Above"), .init(value: CloseSuccessor.Direction.below.rawValue, title: "Below")],
                  { $0.sidebarCloseDirection.rawValue }) { settings, value in CloseSuccessor.Direction(rawValue: value).map { settings.sidebarCloseDirection = $0 } }
        case "loadPinnedTabsOnLaunch": .toggle("Load pinned tabs when Cra opens", "Pinned tabs load in the background when Cra opens.", \.loadPinnedTabsOnLaunch)
        case "renamedPinnedTabsShowPage":
            .toggle("Renamed pinned tabs show the page you’re on", "A renamed pinned tab shows the page’s title once you browse away.", \.renamedPinnedTabsShowPage)
        case "newTabButtonAtTop": .toggle("New Tab button above tabs", "The + New Tab row sits at the top of the tab list.", \.newTabButtonAtTop)
        case "backgroundTabsBelowCurrent":
            .toggle("Open background tabs below the current tab", "Ctrl-clicked links open below the tab you’re reading.", \.backgroundTabsBelowCurrent)
        case "groupCommandClickedLinks": .toggle("Group links you Ctrl-click", "Ctrl-clicking a link puts both tabs in a folder.", \.groupCommandClickedLinks)
        case "splitMiddleClickAddsPane":
            .toggle("Middle-click a link in a split to add a pane", "Middle-click a link in a split to open a new pane.", \.splitMiddleClickAddsPane)
        case "splitMorePanes":
            .toggle("More than four panes in a split", "Up to \(SplitPaneLimit.more) panes in a split, not Arc’s four.", \.splitMorePanes)
        case "blocksAdsAndTrackers":
            .toggle("Block ads and trackers", "Blocks known ad and tracker domains. Turn it off per site.", \.blocksAdsAndTrackers)
        case "adBlockingLevel":
            Control(title: "Blocking", detail: "", options: [Option(value: "standard", title: "Standard"), Option(value: "strict", title: "Strict")],
                    read: { $0.adBlockingLevel == .strict ? "strict" : "standard" },
                    explain: { $0.adBlockingLevel == .strict ? "Adds EasyList and EasyPrivacy. Catches more, breaks a page now and then."
                        : "Well-known ad servers and YouTube ads. Rarely breaks a page." }) { settings, value in
                guard value == "standard" || value == "strict" else { return false }
                settings.adBlockingLevel = value == "strict" ? .strict : .standard
                return true
            }
        case "blockCookieBanners": .toggle("Block cookie banners", "Hides cookie banners from common consent tools.", \.blockCookieBanners)
        case "fingerprintingProtection":
            .toggle("Fingerprinting protection", "Adds faint noise to what fingerprinting sites read.", \.fingerprintingProtection)
        case "httpsOnly":
            .toggle("Always use secure connections", "Load pages over HTTPS, with a warning when a site can’t.", \.httpsOnly)
        case "splitGrid": .toggle("Show four panes as a grid", "Four panes show two by two, not in one row.", \.splitGrid)
        case "splitStacks": .toggle("Stack panes in a split", "Drop a tab on a pane’s top or bottom edge to stack it.", \.splitStacks)
        case "littleWindowOnOptionCommandClick":
            .toggle("Open Little Window when clicking on links with Ctrl+Alt held", "Ctrl+Alt-click opens a link in a Little Window, not Split View.",
                    \.littleWindowOnOptionCommandClick)
        case "openExternalLinksInLittleWindow":
            .toggle("Links from other apps open in Little Window", "Links from other apps open in a Little Window.", \.openExternalLinksInLittleWindow)
        case "littleWindowArchiveAfter":
            .menu("Archive Little Windows after", "Unused Little Windows close after this long.",
                  LittleWindowArchive.allCases.map { Option(value: $0.rawValue, title: $0.label) }, { $0.littleWindowArchiveAfter.rawValue }) { settings, value in
                settings.littleWindowArchiveAfter = LittleWindowArchive(rawValue: value) ?? settings.littleWindowArchiveAfter
            }
        case "peekOnShiftClick":
            .toggle("Open a Peek window when clicking on links with Shift held", "Shift-click opens a link in a Peek over the page.", \.peekOnShiftClick)
        case "peekLinksToOtherSites":
            .toggle("Open a Peek window when clicking on links to other sites", "Links to other sites from pinned tabs open in a Peek.", \.peekLinksToOtherSites)
        case "peekInEveryTab":
            .toggle("Peek at links to other sites in every tab", "Today’s tabs open other sites’ links in a Peek too.", \.peekInEveryTab)
        case "peekExpandInSourceTab":
            .toggle("Ctrl-click Expand opens in the tab", "Ctrl-click Expand to open the page in the tab you peeked from.", \.peekExpandInSourceTab)
        case "peekClosesOnBack":
            .toggle("Go back on a Peek’s first page to close it", "Back on the page a Peek opened with closes the Peek.", \.peekClosesOnBack)
        case "reuseExistingTabs":
            .toggle("Reuse existing tabs", "A link or address already open in this Space switches to its tab.", \.reuseExistingTabs)
        case "followSidebarOrderOnClose":
            .toggle("Follow sidebar order when closing tabs", "Choose whether closing a tab opens the one above or below it.", \.followSidebarOrderOnClose)
        case "reopenClosedTabCurrentSpaceOnly":
            .toggle("Reopen tabs from this Space only", "Ctrl+Shift+T reopens tabs from the Space you’re in.", \.reopenClosedTabCurrentSpaceOnly)
        case "reopenClosedTabKeepsSelection":
            .toggle("Reopen tabs without switching to them", "Ctrl+Shift+T reopens a tab without switching to it.", \.reopenClosedTabKeepsSelection)
        case "recentTabsInCurrentSpace":
            .toggle("Ctrl+Tab stays in the current Space", "Ctrl+Tab lists recent tabs from this Space only.", \.recentTabsInCurrentSpace)
        case "resetPinnedTabsOnLaunch":
            .toggle("Reset pinned tabs when Cra opens", "Pinned tabs start on their pinned page when Cra opens.", \.resetPinnedTabsOnLaunch)
        case "addressBarPlacement":
            .menu("Address bar", "", AddressBarPlacement.allCases.map { .init(value: $0.rawValue, title: $0.title, detail: $0.detail, label: "\($0.title): the address bar \($0.detail.lowercased())") },
                  { $0.addressBarPlacement.rawValue }) { settings, value in AddressBarPlacement(rawValue: value).map { settings.addressBarPlacement = $0 } }
        // GeneralPage.swift's NewTabOpensTile.
        case "newTabOpens":
            .menu("New tab opens", "", [.init(value: NewTabOpens.commandBar.rawValue, title: "Command Bar", detail: "Over the page, as in Arc", label: "Command Bar: Ctrl+T opens the command bar over the page"),
                                        .init(value: NewTabOpens.homePage.rawValue, title: "Home Page", detail: "A New Tab with search, as in Dia", label: "Home Page: Ctrl+T opens a New Tab with the home page"),
                                        .init(value: NewTabOpens.webPage.rawValue, title: "Web Page", detail: "A page or an extension’s", label: "Web Page: Ctrl+T opens a new tab with your page")],
                  { $0.newTabOpens.rawValue }) { settings, value in NewTabOpens(rawValue: value).map { settings.newTabOpens = $0 } }
        case "newTabPageAddress":
            Control(title: "Web page", detail: "Leave it empty for an extension’s new tab page.", read: \.newTabPageAddress, write: { $0.newTabPageAddress = $1; return true }, placeholder: NewTabPage.chromeNewTab)
        case "restoreWindows": .toggle("Restore windows from the last session", "Reopen every window you had open when you quit.", \.restoreWindows)
        case "startOnNewTab":
            .toggle("Start on a new tab", "When Cra opens, it starts on a new tab instead of the tab you used last.", \.startOnNewTab)
        case "warnBeforeQuitting": .toggle("Warn before quitting", "Ctrl+Q asks “Quit Cra?” first.", \.warnBeforeQuitting)
        case "autoPictureInPicture":
            .toggle("Enable Picture in Picture when you leave a video tab", "", \.autoPictureInPicture)
        case "autoPictureInPictureOnSpaceSwitch": .toggle("Also when you switch to another space", "", \.autoPictureInPictureOnSpaceSwitch)
        case "newTabsAtTop": .toggle("New tabs at the top", "A new tab goes above your other tabs instead of below them.", \.newTabsAtTop)
        case "newFoldersAtTop": .toggle("New folders at the top", "New folders go above your pinned tabs.", \.newFoldersAtTop)
        case "optionShiftClickOpensTabInGroup":
            .toggle("Alt+Shift-click opens tab in group", "Alt+Shift-click opens a link in the tab’s group, not a Peek.", \.optionShiftClickOpensTabInGroup)
        case "linksStayInPinnedFolders":
            .toggle("Keep links in pinned folders", "Links you open in a new tab from a pinned folder stay in that folder.", \.linksStayInPinnedFolders)
        default: nil
        }
    }
}
