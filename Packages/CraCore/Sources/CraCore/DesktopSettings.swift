import Foundation

/// Settings on Windows and Linux: the Mac's pages, names and words (UI/Settings), as data the interface draws. Only what
/// the desktop app does is listed: a switch with no effect would be a lie.
public enum DesktopSettings {
    public enum Page: String, CaseIterable, Codable, Sendable {
        case sync, general, profiles, addressBar, sidebar, pages, appIcon, commandBar, previews, behavior, newTabs, views, containers, extensions, shortcuts, about, environment, reports, privacy, agents

        /// The tab it is, or is listed in.
        public var tab: SettingsTab {
            switch self {
            case .sync: .sync
            case .general: .general
            case .profiles: .profiles
            case .addressBar, .sidebar, .pages, .appIcon, .commandBar: .design
            case .previews, .behavior, .newTabs, .views, .containers: .tabs
            case .extensions: .extensions
            case .shortcuts: .shortcuts
            case .about, .environment, .reports: .system
            case .privacy: .privacy
            case .agents: .ai
            }
        }

        public var title: String {
            switch self {
            case .sync, .general, .profiles: tab.title
            // The Mac's page is Reports; there are none here but this.
            case .reports: L10n.tr("Performance")
            case .addressBar, .sidebar, .pages, .appIcon, .about, .environment, .commandBar, .previews, .behavior, .newTabs, .views, .containers, .agents: listed?.title ?? tab.title
            case .privacy, .extensions, .shortcuts: tab.title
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
        /// The languages Cra has (L10nLanguage.choices), and whether the one picked waits for a restart.
        public var languages: [(code: String, name: String)]
        public var restarts: Bool
        public init(isDefaultBrowser: Bool, opensAtLogin: Bool, engine: (choices: [Option], value: String), defaultProfile: String?, languages: [(code: String, name: String)] = [], restarts: Bool = false) {
            (self.isDefaultBrowser, self.opensAtLogin, self.engine, self.defaultProfile) = (isDefaultBrowser, opensAtLogin, engine, defaultProfile)
            (self.languages, self.restarts) = (languages, restarts)
        }
    }

    /// About's first card.
    public struct About: Sendable {
        public var cra: DesktopDiagnostics
        /// Where Cra keeps its data.
        public var folder: String
        public init(cra: DesktopDiagnostics, folder: String) { (self.cra, self.folder) = (cra, folder) }
    }

    /// What About says of updates. No `version`: a build that has none.
    public struct Updates: Sendable {
        public var version: DesktopVersion?
        public var mode: DesktopUpdate.Mode
        public var install: DesktopUpdate.Install
        /// DesktopUpdate.lastCheck.
        public var checked: String
        public init(version: DesktopVersion?, mode: DesktopUpdate.Mode, install: DesktopUpdate.Install = .setup, checked: String) { (self.version, self.mode, self.install, self.checked) = (version, mode, install, checked) }
        var detail: String {
            if install.isPackage, mode == .automatic { return L10n.tr("Yor says when a version is out. Your computer asks for your password to install it.") }
            return install == .package && mode != .off ? L10n.tr("Yor says when a version is out. You update it the way you installed it.") : mode.detail
        }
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
        /// A key before its control (SearchEnginePicker's, for Kagi).
        public var key: Key?
        /// Several, each with what it sends; before its menu when it has one.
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
        /// A slider's ends, its step and what follows its number.
        public var range: [Int]?
        public var step: Int?
        public var unit: String?
        /// Its options are ticked, several at once: `value` is theirs with commas between, or the first one's, which is none.
        public var ticks: Bool?
        /// Several sliders under each other, each a row of its own.
        public var lines: [Row]?
        /// Before its name (SettingsTileRow).
        public var tile: Tile?
    }

    /// A white glyph on 20 points of colour: a setting that changes nothing one could draw. `symbol`: the Mac's name for it.
    public struct Tile: Codable, Equatable, Sendable {
        public enum Colour: String, Codable, Sendable { case blue, purple }
        public var symbol: String
        public var colour: Colour
    }
    private static let tiles: [String: Tile] = [
        "soundEffects": .init(symbol: "speaker.wave.2.fill", colour: .blue), "showLaunchAnimation": .init(symbol: "sparkles", colour: .blue), "swipeBetweenSpaces": .init(symbol: "hand.draw.fill", colour: .blue),
        "shareThemeWithWebsites": .init(symbol: "paintpalette.fill", colour: .purple), "boostsEnabled": .init(symbol: "paintbrush.fill", colour: .purple),
        "autoPictureInPicture": .init(symbol: "play.square", colour: .purple), "autoPictureInPictureOnSpaceSwitch": .init(symbol: "square.stack", colour: .purple),
    ]

    /// `on`: filled.
    public struct Key: Codable, Equatable, Sendable {
        public var value: String
        public var title: String
        public var on: Bool
        public init(value: String, title: String, on: Bool) { (self.value, self.title, self.on) = (value, title, on) }
    }

    public struct Section: Codable, Equatable, Sendable {
        public var title: String?
        public var rows: [Row]
        /// Under the card.
        public var footnote: String?
        /// Buttons of their own under it, each with what it sends.
        public var buttons: [Option]?
        /// What it is about (SettingsBlurb), over the card in place of the title, which the search still says.
        public var intro: String?
        /// Its switches are boxes to tick, on one card without lines (PreviewsPage).
        public var checks: Bool?
    }

    private static func intro(_ page: Page, _ title: String?) -> String? {
        switch (page, title) {
        case (.previews, _): L10n.tr("Save a click! Hover your mouse over a Folder, Pinned, or Favorited tab to quickly preview what you need from that site!")
        case (.views, L10n.tr("Little Window")): L10n.tr("Little Window is a smaller, simpler window. It’s perfect for quick lookups and reading funny tweets your friends send you.")
        case (.views, L10n.tr("Peek")): L10n.tr("Peek is a way to preview a link without opening a new tab. It’s perfect for quickly looking at a link from an email, news article, or tweet.")
        default: nil
        }
    }

    /// `listsInUse`: the block lists' rules and how many lists they come from. `browsers`: those on this computer to import from.
    public static func sections(_ page: Page, _ settings: AppSettings,
                                listsInUse: (rules: Int, lists: Int)? = nil, toolbarKeys: String? = nil, system: System? = nil, browsers: [String] = [], sync: DesktopSync? = nil, updates: Updates? = nil, shortcutEverywhere: Row? = nil, about: About? = nil, windowsMove: Bool = true, home: String = NSHomeDirectory(), now: Date = Date()) -> [Section] {
        layout(page).compactMap { title, ids in
            if ids == ["sync"] { return (sync ?? DesktopSync()).section(home: home, now: now) }
            if ids == ["about"], about == nil { return nil }
            if title == "Updates", updates == nil { return nil }
            if ids == ["newTabPageAddress"], settings.newTabOpens != .webPage { return nil }
            return Section(title: title, rows: ids.compactMap { id in
                // General's, of this computer (GeneralPage.swift).
                switch id {
                case "defaultBrowser":
                    return system.map { system in
                        system.isDefaultBrowser
                            ? Row(id: id, title: L10n.tr("Default browser"), detail: L10n.tr("Links you click in other apps open in Cra."), value: "", note: L10n.tr("Default"))
                            : Row(id: id, title: L10n.tr("Default browser"), detail: L10n.tr("Links you click in other apps open in another browser. Cra works best as your default browser."), value: "", button: L10n.tr("Make Default"))
                    }
                case "searchEngine":
                    return system.map { Row(id: id, title: L10n.tr("Search engine"), detail: $0.defaultProfile.map { L10n.tr("What \($0) searches with. Profiles sets the rest.") } ?? L10n.tr("What the command bar searches with."),
                                            value: $0.engine.value, options: $0.engine.choices) }
                // LanguageMenu.swift. One that no longer ships starts Cra as the computer's would, and the menu says so.
                case "language":
                    return system.map { system in
                        Row(id: id, title: L10n.tr("Language"), detail: L10n.tr("Websites keep their own language."), value: system.languages.first { $0.code == settings.language }?.code ?? "",
                            options: [.init(value: "", title: L10n.tr("Same as computer"))] + system.languages.enumerated().map { .init(value: $1.code, title: $1.name, rule: $0 == 0 ? true : nil) },
                            buttons: system.restarts ? [.init(value: "restartCra", title: L10n.tr("Restart Cra"))] : nil)
                    }
                case "openAtLogin":
                    return system.map { Row(id: id, title: L10n.tr("Open Cra at login"), detail: L10n.tr("Cra opens by itself when you log in to your computer."), value: $0.opensAtLogin ? "on" : "off") }
                case "about":
                    return about.map { Row(id: id, title: $0.cra.name, detail: $0.cra.engineLabel, value: "", button: L10n.tr("Copy the Cra version"), note: $0.folder) }
                case "credits":
                    return Row(id: id, title: L10n.tr("Based on Cra by Victor Kildahl"), detail: L10n.tr("Open source, under the MIT License. Its engine is Chromium."), value: "",
                               buttons: [.init(value: "craSite", title: L10n.tr("Website")), .init(value: "credits", title: L10n.tr("Licenses"))])
                case "support":
                    return Row(id: id, title: L10n.tr("Support Yor"), detail: L10n.tr("Yor is free and stays free. A gift helps it move faster."), value: "",
                               buttons: [.init(value: "sponsors", title: "GitHub Sponsors"), .init(value: "kofi", title: "Ko-fi")])
                case "updates":
                    return updates.map { Row(id: id, title: L10n.tr("Update Cra"), detail: $0.detail, value: $0.mode.rawValue, options: DesktopUpdate.Mode.allCases.map { .init(value: $0.rawValue, title: $0.title) }) }
                case "checkForUpdates":
                    return updates.map { Row(id: id, title: $0.version.map { L10n.tr("Cra \($0)") } ?? L10n.tr("Cra"), detail: $0.checked, value: "", button: L10n.tr("Check for Updates…"), busy: $0.version == nil ? true : nil) }
                // DesktopGlobalKey's, which knows the keys and what the system answered.
                case DesktopGlobalKey.setting where shortcutEverywhere != nil: return shortcutEverywhere
                default: break
                }
                if id == "blockLists" {
                    return Row(id: id, title: L10n.tr("Block lists"), detail: L10n.tr("Pick lists one by one, add a list by its address or write your own filters.")
                                   + (listsInUse.map { " " + BlockListCount.inUse(rules: $0.rules, lists: $0.lists) } ?? ""), value: "", button: L10n.tr("Advanced…"))
                }
                // "Your data" (MemberCardView.swift).
                switch id {
                case "importData":
                    return Row(id: id, title: L10n.tr("Import from another browser"),
                               detail: browsers.isEmpty ? L10n.tr("Bring bookmarks from any browser’s file.")
                                   : L10n.tr("Bring tabs and passwords from \(browsers.prefix(2).joined(separator: ", ")) and more."), value: "", button: L10n.tr("Import…"))
                case "exportSpaces":
                    return Row(id: id, title: L10n.tr("Export spaces and pinned tabs"), detail: L10n.tr("Save favorites and pinned tabs as a bookmarks file."), value: "", button: L10n.tr("Export…"))
                case "exportData":
                    return Row(id: id, title: L10n.tr("Export spaces and tabs as text"), detail: L10n.tr("Save every space and its tabs as Markdown."), value: "", button: L10n.tr("Export Data"))
                default: break
                }
                if id == "routes" {
                    return Row(id: id, title: L10n.tr("Choose where links open inside Cra."), detail: L10n.tr("Send links from other apps to the space you choose, by what their address contains.")
                                   + (settings.linkRoutes.isEmpty ? "" : settings.linkRoutes.count == 1 ? L10n.tr(" 1 route set.") : L10n.tr(" \(settings.linkRoutes.count) routes set.")), value: "", button: L10n.tr("Air Traffic Control…"))
                }
                if id == "quickActions" {
                    return Row(id: id, title: L10n.tr("Quick Actions"), detail: L10n.tr("Aliases that open URLs or run JavaScript from the command bar."), value: "", button: L10n.tr("Edit…"))
                }
                if id == "linkHandlers" {
                    return Row(id: id, title: L10n.tr("Websites that open links"), detail: L10n.tr("Sites like Gmail that open email links instead of an app."), value: "", button: L10n.tr("Websites…"))
                }
                if id == "translation" {
                    return Row(id: id, title: L10n.tr("Languages"), detail: L10n.tr("The languages on this computer, and those to always or never translate."), value: "", button: L10n.tr("Languages…"))
                }
                if id == "watchedPages" {
                    return settings.notifyMe ? Row(id: id, title: L10n.tr("Watched Pages"), detail: L10n.tr("What each is watched for, and how its last check went."), value: "", button: L10n.tr("Pages…")) : nil
                }
                if id == "installedApps" {
                    return Row(id: id, title: L10n.tr("Sites installed as apps"), detail: L10n.tr("Each has its own window and icon. Open or remove them here."), value: "", button: L10n.tr("Apps…"))
                }
                if id == "clearData" {
                    return Row(id: id, title: L10n.tr("Clear browsing data"), detail: L10n.tr("Delete history, cookies and cache."), value: "", button: L10n.tr("Clear…"))
                }
                // Under Wayland no program places its own window.
                if id == "pictureInPictureTucksAway", !windowsMove { return nil }
                if id == "autoPictureInPictureOnSpaceSwitch", !settings.autoPictureInPicture { return nil }
                if id == "adBlockingLevel", !settings.blocksAdsAndTrackers { return nil }
                if id == "nowPlayingStyle", !SettingsGate.playerArtwork.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "nowPlayingArtworkGradient", !SettingsGate.playerGradient.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "nowPlayingTint", !SettingsGate.playerTint.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "tabSleepAfter", !settings.tabSleepTimerEnabled { return nil }
                if id == "tabSleepMemoryLevel", !settings.tabSleepForMemory { return nil }
                if id == "keepActiveSites" {
                    let n = settings.keepActiveSites.count
                    return Row(id: id, title: L10n.tr("Always keep these sites active"), detail: L10n.tr("These sites never go to sleep.") + (n == 0 ? "" : n == 1 ? L10n.tr(" 1 site listed.") : L10n.tr(" \(n) sites listed.")),
                               value: "", button: L10n.tr("Sites…"))
                }
                if id == "lightWebsites" {
                    guard SettingsGate.sitesKeptLight.isOpen(SettingsGate.State(settings: settings)) else { return nil }
                    let n = settings.lightWebsiteList.count
                    return Row(id: id, title: L10n.tr("Sites kept light"), detail: L10n.tr("These sites stay light.") + (n == 0 ? "" : n == 1 ? L10n.tr(" 1 site listed.") : L10n.tr(" \(n) sites listed.")),
                               value: "", button: L10n.tr("Sites…"))
                }
                if id == "tabSize" {
                    return Row(id: id, title: L10n.tr("Tab size"), detail: L10n.tr("Tab height, text size and corner roundness."), value: "",
                               lines: ["tabHeight", "tabTextSize", "cornerRoundness"].compactMap { control($0)?.row($0, settings) })
                }
                if id == "edgeToEdgeRoundedCorners", !SettingsGate.roundedCorners.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "autoHideToolbar" || id == "revealToolbarAtOnce", !SettingsGate.toolbarAutoHide.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "siteIconsOnFolders", !SettingsGate.siteIconsOnFolders.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "revealToolbarAtOnce", !settings.autoHideToolbar { return nil }
                if id == "titleBarWait", settings.windowButtons != .hidden { return nil }
                if id == "sidebarCloseDirection", !settings.followSidebarOrderOnClose { return nil }
                if id == "toolbarShowsFullURL", !SettingsGate.toolbarFullURL.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "suggestionsUnderToolbarAddress", !SettingsGate.toolbarSuggestions.isOpen(SettingsGate.State(settings: settings)) { return nil }
                if id == "peekInEveryTab", !SettingsGate.peekInEveryTab.isOpen(SettingsGate.State(settings: settings)) { return nil }
                var row = control(id)?.row(id, settings)
                row?.tile = tiles[id]
                return row
            }, footnote: ids == ["addressBarPlacement"] ? toolbarKeys.map { L10n.tr("\($0) switches it too.") }
                : ids == ["newTabOpens"] && settings.newTabOpens != .webPage ? L10n.tr("Right-click the Home Page to add your own sites.")
                : title == "Memory" ? sleepNote(settings) : nil,
               buttons: page == .about && ids.contains("warnBeforeQuitting") ? [Option(value: "moreSettings", title: L10n.tr("More Settings…")), Option(value: "resetTranslation", title: L10n.tr("Reset Translated-site Prompts"))] : nil,
               intro: intro(page, title), checks: page == .previews ? true : nil)
        }
    }

    /// SystemEnvironmentPage.tabSleepNote.
    private static func sleepNote(_ s: AppSettings) -> String {
        var note = L10n.tr("Tabs playing sound, recording or holding text you typed stay in memory.")
        if s.tabSleepTimerEnabled, TabSleepPolicy.timer(s.tabSleepAfter).keepsRecentTabs {
            note += s.tabSleepForMemory ? L10n.tr(" So do the 10 tabs you used last, unless the computer is short of memory.") : L10n.tr(" So do the 10 tabs you used last.")
        }
        if !s.keepActiveSites.isEmpty, s.tabSleepForMemory { note += L10n.tr(" Sites you keep active are the last to go when the computer is short of memory.") }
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
        case .sync: [(L10n.tr("Sync"), ["sync"]), (L10n.tr("Your data"), ["importData", "exportSpaces", "exportData"])]
        case .general: [(L10n.tr("Address bar"), ["addressBarPlacement"]), (L10n.tr("New tab opens"), ["newTabOpens"]), (nil, ["newTabPageAddress"]),
                         (L10n.tr("Browsing"), ["defaultBrowser", "searchEngine", "language"]), (L10n.tr("When Cra opens"), ["openAtLogin", "restoreWindows", "startOnNewTab"])]
        case .about: [(nil, ["about"]), (nil, ["support"]), (nil, ["credits"]), (L10n.tr("Updates"), ["updates", "checkForUpdates"]), (L10n.tr("Opening and quitting"), ["warnBeforeQuitting"])]
        // Without what has no effect here: the haptics' and the engine's.
        case .environment: [(nil, ["soundEffects", "showLaunchAnimation", "swipeBetweenSpaces"]), (L10n.tr("Memory"), ["tabSleepTimerEnabled", "tabSleepAfter", "tabSleepForMemory", "tabSleepMemoryLevel", "keepActiveSites"]), (L10n.tr("Power"), ["powerSavingMode"])]
        case .pages: [(nil, ["pageEdges", "edgeToEdgeRoundedCorners", "windowButtons", "titleBarWait", "autoHideToolbar", "revealToolbarAtOnce", "darkenWebsites", "lightWebsites", "showReaderButton"]), (nil, ["shareThemeWithWebsites", "boostsEnabled"]), (nil, ["notifyMe", "watchedPages"])]
        case .addressBar: [(nil, ["editAddressInPlace", "suggestionsUnderToolbarAddress", "toolbarShowsFullURL"])]
        case .sidebar: [(nil, ["spaceHeader", "translucentSidebar", "sidebarFollowsPage", "sidebarSide", "floatingSidebarOutline", "libraryClickBesideCloses"]), (L10n.tr("Tabs"), ["tabSize", "tabColors", "selectedTabGlow", "tabHoverCard"]),
                        (L10n.tr("Favorites"), ["favoriteLogoOutline", "favoritesPerRow", "stretchLastFavoritesRow", "narrowSidebar"]),
                        (L10n.tr("Folders"), ["folderCards", "siteIconsOnFolders", "showLoadedTabsInClosedFolders", "moreFolderIcons"]),
                        (L10n.tr("Player"), ["sidebarPlayer", "nowPlayingTint", "nowPlayingStyle", "nowPlayingArtworkGradient"])]
        case .commandBar: [(nil, ["commandBarSiteColor", "siteSearchHistory", "commandBarRecentRows", "commandBarRows", "commandBarCurrentSpaceOnly"]), (nil, ["quickActions"])]
        case .previews: [(nil, ["folderPreviews", "calendarHoverPreview", "favoritePreviews", "outlookCalendarPreviews", "outlookMailPreviews", "recentPagesPreviews", "notionCalendarPreviews", "pullRequestPreviews"])]
        case .behavior: [(nil, ["reuseExistingTabs", "tidyTabs", "manualTabHeaders", "sharedFavorites", "favoritesInDraggedOutWindows", "openPinnedTabsInToday", "autoArchiveToast", "followSidebarOrderOnClose", "sidebarCloseDirection", "reopenClosedTabCurrentSpaceOnly", "reopenClosedTabKeepsSelection",
                                "recentTabsInCurrentSpace", "tabSwitcherRingsAcrossSpaces", "fadeUnloadedTabs", "resetPinnedTabsOnLaunch", "loadPinnedTabsOnLaunch", "renamedPinnedTabsShowPage"]),
                         (L10n.tr("Links"), ["routes", "linkHandlers", "installedApps", "appLinks"]),
                         (L10n.tr("Videos"), ["pictureInPictureTucksAway", "autoPictureInPicture", "autoPictureInPictureOnSpaceSwitch"])]
        case .newTabs: [(nil, ["newTabsAtTop", "newFoldersAtTop", "newTabButtonAtTop", "openLinksInForeground", "backgroundTabsBelowCurrent", "groupCommandClickedLinks", "optionShiftClickOpensTabInGroup", "linksStayInPinnedFolders"])]
        case .views: [(L10n.tr("Little Window"), ["littleWindowShortcutEverywhere", "littleWindowOnOptionCommandClick", "openExternalLinksInLittleWindow", "autoHideLittleWindowToolbar", "littleWindowArchiveAfter"]),
                      (L10n.tr("Peek"), ["peekOnShiftClick", "peekLinksToOtherSites", "peekInEveryTab", "peekExpandInSourceTab", "autoHidePeekToolbar", "peekClosesOnBack"]),
                      (L10n.tr("Split View"), ["splitMiddleClickAddsPane", "splitMorePanes", "splitGrid", "splitStacks"])]
        case .privacy: [(L10n.tr("Content blocking"), ["blocksAdsAndTrackers", "adBlockingLevel", "blockCookieBanners", "fingerprintingProtection", "blockLists"]),
                        (L10n.tr("Connection security"), ["httpsOnly"]), (L10n.tr("Data"), ["clearData"]), (L10n.tr("Translation"), ["translation"])]
        // Its lists are DesktopContainers'.
        case .containers: [(nil, ["tabContainersEnabled"])]
        // DesktopProfiles, DesktopExtensionList and DesktopAppIcon have their cards.
        // Under the list (Extensions.svelte), as the Mac's pane has them.
        case .extensions: [(L10n.tr("Popups"), ["extensionPopupsAttachedToIcon"]), (L10n.tr("Side panels"), ["sidePanelHeaderAbove"])]
        case .profiles, .shortcuts, .appIcon, .agents: []
        // DesktopPerformance's.
        case .reports: []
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
        var step: Int?
        var unit: String?
        var ticks: Bool?

        func row(_ id: String, _ settings: AppSettings) -> Row {
            Row(id: id, title: title, detail: explain?(settings) ?? detail, value: read(settings), options: options,
                pictures: options?.contains { $0.detail != nil } == true ? true : nil, placeholder: placeholder, range: range, step: step, unit: unit, ticks: ticks)
        }

        /// SettingsPointsSlider: whole numbers from one end to the other.
        static func slider(_ title: String, _ detail: String, _ range: ClosedRange<Double>, step: Double = 1, unit: String? = nil,
                           _ read: @escaping (AppSettings) -> Double, _ write: @escaping (inout AppSettings, Double) -> Void) -> Control {
            Control(title: title, detail: detail, read: { String(Int(read($0))) }, write: { settings, value in
                guard let n = Int(value) else { return false }
                write(&settings, min(range.upperBound, max(range.lowerBound, Double(n))))
                return true
            }, range: [Int(range.lowerBound), Int(range.upperBound)], step: step == 1 ? nil : Int(step), unit: unit)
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
        case "commandBarSiteColor":
            .toggle(L10n.tr("Fill the command bar with the site’s color"), L10n.tr("Site searches, like YouTube’s, take the site’s color."), \.commandBarSiteColor)
        case "siteSearchHistory":
            .toggle(L10n.tr("Past searches in site search"), L10n.tr("List what you searched for on the site before."), \.siteSearchHistory)
        case "openPinnedTabsInToday":
            .toggle(L10n.tr("Open pinned tabs in Today"), L10n.tr("Clicking a pinned tab opens its saved page in a new Today tab. The pin stays unchanged."), \.openPinnedTabsInToday)
        case "commandBarRecentRows":
            .menu(L10n.tr("Recent tabs"), L10n.tr("Recent tabs listed before you type."), numbers(CommandBarRowWindow.recentRowChoices) + [Option(value: "0", title: L10n.tr("None"))],
                  { String($0.commandBarRecentRows) }) { $0.commandBarRecentRows = Int($1) ?? $0.commandBarRecentRows }
        case "commandBarRows":
            .menu(L10n.tr("Results"), L10n.tr("Results listed as you type."), numbers(CommandBarRowWindow.rowChoices),
                  { String($0.commandBarRows) }) { $0.commandBarRows = Int($1) ?? $0.commandBarRows }
        case "commandBarCurrentSpaceOnly": .toggle(L10n.tr("Only this space’s tabs"), L10n.tr("Find open tabs in this space only."), \.commandBarCurrentSpaceOnly)
        case "darkenWebsites": .toggle(L10n.tr("Dark websites"), L10n.tr("Light-only sites are drawn dark too."), \.darkenWebsites)
        case "shareThemeWithWebsites": .toggle(L10n.tr("Allow websites to get your theme data"), "", \.shareThemeWithWebsites)
        case "boostsEnabled": .toggle(L10n.tr("Enable Boosts on websites you visit"), "", \.boostsEnabled)
        case "appLinks":
            .menu(L10n.tr("Links to other sites in apps"), L10n.tr("A link you click in an installed app to another site opens in Cra, through Air Traffic Control, or stays in the app’s window."),
                  WebAppLinkPolicy.allCases.map { Option(value: $0.rawValue, title: $0.label) }, { $0.appLinks.rawValue }) { $0.appLinks = WebAppLinkPolicy(rawValue: $1) ?? $0.appLinks }
        case "extensionPopupsAttachedToIcon": .toggle(L10n.tr("Attach popups to their icon"), L10n.tr("Popups point at their button, as in Safari and Chrome."), \.extensionPopupsAttachedToIcon)
        case "sidePanelHeaderAbove": .toggle(L10n.tr("Show the side panel’s name above its page"), L10n.tr("The side panel’s name sits above its page, as in Dia."), \.sidePanelHeaderAbove)
        case "notifyMe": .toggle(L10n.tr("Notify Me"), L10n.tr("Cra watches a page for you and tells you when it changes. Right-click its tab to begin."), \.notifyMe)
        case "tabContainersEnabled": .toggle(L10n.tr("Use tab containers"), L10n.tr("Offer containers in tab and space menus."), \.tabContainersEnabled)
        case "showReaderButton": .toggle(L10n.tr("Show the Reader button"), L10n.tr("A Reader button on article pages. Ctrl+Alt+R opens Reader either way."), \.showReaderButton)
        case "editAddressInPlace": .toggle(L10n.tr("Edit the address in place"), L10n.tr("Click the address to edit it in place. Ctrl+L still opens the command bar."), \.editAddressInPlace)
        case "suggestionsUnderToolbarAddress":
            .toggle(L10n.tr("Show suggestions under the toolbar’s address"), L10n.tr("Click the toolbar’s address or press Ctrl+L to edit it in place, with suggestions below."), \.suggestionsUnderToolbarAddress)
        case "toolbarShowsFullURL": .toggle(L10n.tr("Show full URL"), L10n.tr("The toolbar shows the whole address, not only the site."), \.toolbarShowsFullURL)
        case "spaceHeader":
            .menu(L10n.tr("Space header"), L10n.tr("When the space’s name shows above your tabs."), SpaceHeaderChoice.allCases.map { .init(value: $0.rawValue, title: $0.title) },
                  { SpaceHeaderChoice($0).rawValue }) { settings, value in SpaceHeaderChoice(rawValue: value).map { settings = $0.applied(to: settings) } }
        case "translucentSidebar": .toggle(L10n.tr("Translucent sidebar"), L10n.tr("The sidebar and window turn to glass."), \.translucentSidebar)
        case "sidebarFollowsPage": .toggle(L10n.tr("Sidebar follows the page"), L10n.tr("The sidebar takes the color of the page you’re on."), \.sidebarFollowsPage)
        case "sidebarSide":
            Control(title: L10n.tr("Sidebar on the right"), detail: L10n.desktop("The sidebar sits on the right, under the window’s buttons."), read: { $0.sidebarSide == .right ? "on" : "off" }) { settings, value in
                guard value == "on" || value == "off" else { return false }
                settings.sidebarSide = value == "on" ? .right : .left
                return true
            }
        case "floatingSidebarOutline": .toggle(L10n.tr("Floating sidebar outline"), L10n.tr("A thin white edge on the floating sidebar in dark mode."), \.floatingSidebarOutline)
        case "libraryClickBesideCloses": .toggle(L10n.tr("Click beside the Library closes it"), L10n.tr("Clicking the page beside the open Library closes it."), \.libraryClickBesideCloses)
        case "sidebarPlayer": .toggle(L10n.tr("Sidebar player"), L10n.tr("Shows what other tabs are playing at the bottom of the sidebar."), \.sidebarPlayer)
        case "nowPlayingTint":
            Control(title: L10n.tr("Player in the space’s colour"), detail: L10n.tr("The player takes your space’s colour."), read: { $0.nowPlayingTint == .theme ? "on" : "off" }) { settings, value in
                guard value == "on" || value == "off" else { return false }
                settings.nowPlayingTint = value == "on" ? .theme : .arc
                return true
            }
        case "nowPlayingArtworkGradient": .toggle(L10n.tr("Artwork gradient"), L10n.tr("The expanded player takes its colours from the album artwork."), \.nowPlayingArtworkGradient)
        case "nowPlayingStyle":
            Control(title: L10n.tr("Player with artwork"), detail: L10n.tr("A slim player with artwork, progress and 15-second skips."), read: { $0.nowPlayingStyle == .island ? "on" : "off" }) { settings, value in
                guard value == "on" || value == "off" else { return false }
                settings.nowPlayingStyle = value == "on" ? .island : .arc
                return true
            }
        // SystemPages.swift's: the sound of a capture.
        case "showLaunchAnimation": .toggle(L10n.tr("Show launch animation"), "", \.showLaunchAnimation)
        case "soundEffects": .toggle(L10n.tr("Play Yor sound effects"), "", \.soundEffects)
        // SystemPages.swift's Memory.
        case "tabSleepTimerEnabled":
            .toggle(L10n.tr("Free memory from unused tabs"), L10n.tr("Unused tabs are freed from memory and reload when opened."), \.tabSleepTimerEnabled)
        case "tabSleepAfter":
            .menu(L10n.tr("After"), "", TabSleepThreshold.allCases.map { .init(value: "\($0.rawValue)", title: $0.label) }, { "\($0.tabSleepAfter.rawValue)" }) { settings, value in
                TabSleepThreshold.allCases.first { "\($0.rawValue)" == value }.map { settings.tabSleepAfter = $0 }
            }
        case "tabSleepForMemory":
            .toggle(L10n.tr("Free memory when the computer runs short"), L10n.tr("When memory runs short, the longest-hidden tabs are freed."), \.tabSleepForMemory)
        case "tabSleepMemoryLevel":
            .menu(L10n.tr("When"), "", TabSleepMemoryLevel.allCases.map { .init(value: $0.rawValue, title: $0.label) }, { $0.tabSleepMemoryLevel.rawValue }) { settings, value in
                TabSleepMemoryLevel(rawValue: value).map { settings.tabSleepMemoryLevel = $0 }
            }
        // The windows' shadows, which the Mac's drops, are the system's here; Chromium's Energy Saver does the saving.
        case "powerSavingMode":
            .menu(L10n.tr("Power saving mode"), L10n.tr("Pages draw fewer frames and do less in the background, like Arc’s Battery Saver."), PowerSaving.allCases.map { .init(value: $0.rawValue, title: $0.title) },
                  { $0.powerSaving.rawValue }) { settings, value in PowerSaving(rawValue: value).map { settings.powerSaving = $0 } }
        case "favoritesPerRow":
            .slider(L10n.tr("Favorites per row"), L10n.tr("How many favorites sit side by side."), Double(FavoritesLayout.perRowRange.lowerBound)...Double(FavoritesLayout.perRowRange.upperBound),
                    { Double(FavoritesLayout.clampedPerRow($0.favoritesPerRow)) }) { $0.favoritesPerRow = FavoritesLayout.clampedPerRow(Int($1)) }
        // DesignPages.swift.
        case "tabHeight": .slider(L10n.tr("Height"), "", TabSize.heightRange, { TabSize.clampedHeight($0.tabHeight) }) { $0.tabHeight = $1 }
        case "tabTextSize": .slider(L10n.tr("Text"), "", TabSize.textRange, { TabSize.clampedText($0.tabTextSize) }) { $0.tabTextSize = $1 }
        case "cornerRoundness":
            .slider(L10n.tr("Corners"), "", CornerRoundness.percentRange, step: CornerRoundness.percentStep, unit: "%", { CornerRoundness.clampedPercent($0.cornerRoundness) }) { $0.cornerRoundness = CornerRoundness.clampedPercent($1) }
        case "selectedTabGlow":
            .menu(L10n.tr("Selected tab glow"), L10n.tr("A bright edge and soft glow on the open tab."), SelectedTabGlow.allCases.map { .init(value: $0.rawValue, title: $0.title) },
                  { $0.selectedTabGlow.rawValue }) { settings, value in SelectedTabGlow(rawValue: value).map { settings.selectedTabGlow = $0 } }
        case "favoriteLogoOutline": .toggle(L10n.tr("Colorful favorite outline"), L10n.tr("The open favorite’s rim takes every color in its logo."), \.favoriteLogoOutline)
        case "narrowSidebar": .toggle(L10n.tr("Fit more in a narrow sidebar"), L10n.tr("Smaller favorites and icons for a sidebar under 200 pt."), \.narrowSidebar)
        case "pageEdges":
            .slider(L10n.tr("Page edges"), L10n.tr("The margin around pages, down to edge to edge."), PageEdges.range, unit: " px", PageEdges.value) { $0 = PageEdges.applied($1, to: $0) }
        case "edgeToEdgeRoundedCorners": .toggle(L10n.tr("Rounded corners"), L10n.tr("Edge-to-edge pages keep their rounded corners."), \.edgeToEdgeRoundedCorners)
        case "fadeUnloadedTabs":
            Control(title: L10n.tr("Fade tabs that aren’t loaded"), detail: L10n.tr("Tabs that aren’t loaded show faded, and so do folders of them."), options: UnloadedTabFadeChoice.desktopOptions,
                    read: { UnloadedTabFadeChoice($0).desktopValue }, write: { settings, value in
                guard let choice = UnloadedTabFadeChoice(desktopValue: value) else { return false }
                settings = choice.applied(to: settings)
                return true
            }, ticks: true)
        case "stretchLastFavoritesRow": .toggle(L10n.tr("Stretch the last row of favorites"), L10n.tr("A short last row of favorites fills the width."), \.stretchLastFavoritesRow)
        case "tabHoverCard": .toggle(L10n.tr("Tab card on hover"), L10n.tr("Hover a tab for a card with its name and quick actions."), \.tabHoverCard)
        case "tabColors": .toggle(L10n.tr("Tab colors"), L10n.tr("Right-click a tab ▸ Tab Color tints its row."), \.tabColors)
        case "swipeBetweenSpaces": .toggle(L10n.tr("Swipe between spaces in the sidebar"), L10n.tr("Two fingers across the sidebar go from space to space."), \.swipeBetweenSpaces)
        case "siteIconsOnFolders": .toggle(L10n.tr("Site icons on folders"), L10n.tr("A folder shows its first tab’s site icon."), \.siteIconsOnFolders)
        // Without the Mac's suggestions, which are Apple's own AI.
        case "moreFolderIcons": .toggle(L10n.tr("More folder icons"), L10n.tr("Change Icon… offers emoji, and an icon can take the folder’s place."), \.moreFolderIcons)
        case "manualTabHeaders": .toggle(L10n.tr("Create Today headers manually"), L10n.tr("Right-click selected Today tabs ▸ New Header names a group."), \.manualTabHeaders)
        case "folderCards": .toggle(L10n.tr("Open folders on cards"), L10n.tr("An open folder sits on a colored card, as in Dia."), \.folderCards)
        case "showLoadedTabsInClosedFolders": .toggle(L10n.tr("Show loaded tabs in closed folders"), L10n.tr("A closed folder keeps its loaded tabs in sight."), \.showLoadedTabsInClosedFolders)
        // The shell moves the favorites as it turns (SidebarStore.setFavoritesShared).
        case "favoritesInDraggedOutWindows": .toggle(L10n.tr("Show Favorites in dragged-out windows"), L10n.tr("Drag a tab out and its window has your Favorites too."), \.favoritesInDraggedOutWindows)
        case "sharedFavorites": .toggle(L10n.tr("Share Favorites across Spaces"), L10n.tr("Spaces on the same profile share their Favorites."), \.sharedFavorites)
        // No Apple Intelligence: TidyTabs+Rules.swift.
        case "tidyTabs": .toggle(L10n.tr("Tidy Tabs"), L10n.tr("With six or more Today tabs, Tidy beside Clear sorts them into groups, by subject and by site. It works on this computer, without AI."), \.tidyTabs)
        case "autoArchiveToast": .toggle(L10n.tr("Show a toast when tabs are archived"), L10n.tr("A toast says how many tabs were archived."), \.autoArchiveToast)
        case "sidebarCloseDirection":
            .menu(L10n.tr("Prefer the tab"), "", [.init(value: CloseSuccessor.Direction.above.rawValue, title: L10n.tr("Above")), .init(value: CloseSuccessor.Direction.below.rawValue, title: L10n.tr("Below"))],
                  { $0.sidebarCloseDirection.rawValue }) { settings, value in CloseSuccessor.Direction(rawValue: value).map { settings.sidebarCloseDirection = $0 } }
        case "loadPinnedTabsOnLaunch": .toggle(L10n.tr("Load pinned tabs when Cra opens"), L10n.tr("Pinned tabs load in the background when Cra opens."), \.loadPinnedTabsOnLaunch)
        case "renamedPinnedTabsShowPage":
            .toggle(L10n.tr("Renamed pinned tabs show the page you’re on"), L10n.tr("A renamed pinned tab shows the page’s title once you browse away."), \.renamedPinnedTabsShowPage)
        case "perfRecording": .toggle(L10n.tr("Record performance"), "", \.perfRecording)
        case "perfHidesSiteNames": .toggle(L10n.tr("Hide site names"), "", \.perfHidesSiteNames)
        case "openLinksInForeground": .toggle(L10n.tr("Switch to links opened in new tabs"), L10n.tr("“Open Link in New Tab” brings the new tab to the front."), \.openLinksInForeground)
        case "newTabButtonAtTop": .toggle(L10n.tr("New Tab button above tabs"), L10n.tr("The + New Tab row sits at the top of the tab list."), \.newTabButtonAtTop)
        case "backgroundTabsBelowCurrent":
            .toggle(L10n.tr("Open background tabs below the current tab"), L10n.tr("Ctrl-clicked links open below the tab you’re reading."), \.backgroundTabsBelowCurrent)
        case "groupCommandClickedLinks": .toggle(L10n.tr("Group links you Ctrl-click"), L10n.tr("Ctrl-clicking a link puts both tabs in a folder."), \.groupCommandClickedLinks)
        case "splitMiddleClickAddsPane":
            .toggle(L10n.tr("Middle-click a link in a split to add a pane"), L10n.tr("Middle-click a link in a split to open a new pane."), \.splitMiddleClickAddsPane)
        case "splitMorePanes":
            .toggle(L10n.tr("More than four panes in a split"), L10n.tr("Up to \(SplitPaneLimit.more) panes in a split, not Arc’s four."), \.splitMorePanes)
        case "blocksAdsAndTrackers":
            .toggle(L10n.tr("Block ads and trackers"), L10n.tr("Blocks known ad and tracker domains. Turn it off per site."), \.blocksAdsAndTrackers)
        case "adBlockingLevel":
            Control(title: L10n.tr("Blocking"), detail: "", options: [Option(value: "standard", title: L10n.tr("Standard")), Option(value: "strict", title: L10n.tr("Strict"))],
                    read: { $0.adBlockingLevel == .strict ? "strict" : "standard" },
                    explain: { $0.adBlockingLevel == .strict ? L10n.tr("Adds EasyList and EasyPrivacy. Catches more, breaks a page now and then.")
                        : L10n.tr("Well-known ad servers and YouTube ads. Rarely breaks a page.") }) { settings, value in
                guard value == "standard" || value == "strict" else { return false }
                settings.adBlockingLevel = value == "strict" ? .strict : .standard
                return true
            }
        case "blockCookieBanners": .toggle(L10n.tr("Block cookie banners"), L10n.tr("Hides cookie banners from common consent tools."), \.blockCookieBanners)
        case "fingerprintingProtection":
            .toggle(L10n.tr("Fingerprinting protection"), L10n.tr("Adds faint noise to what fingerprinting sites read."), \.fingerprintingProtection)
        case "httpsOnly":
            .toggle(L10n.tr("Always use secure connections"), L10n.tr("Load pages over HTTPS, with a warning when a site can’t."), \.httpsOnly)
        case "splitGrid": .toggle(L10n.tr("Show four panes as a grid"), L10n.tr("Four panes show two by two, not in one row."), \.splitGrid)
        case "splitStacks": .toggle(L10n.tr("Stack panes in a split"), L10n.tr("Drop a tab on a pane’s top or bottom edge to stack it."), \.splitStacks)
        case DesktopGlobalKey.setting:
            .toggle(L10n.tr("Open Little Window with a shortcut in any app"), "", \.littleWindowShortcutEverywhere)
        case "littleWindowOnOptionCommandClick":
            .toggle(L10n.tr("Open Little Window when clicking on links with Ctrl+Alt held"), L10n.tr("Ctrl+Alt-click opens a link in a Little Window, not Split View."),
                    \.littleWindowOnOptionCommandClick)
        case "openExternalLinksInLittleWindow":
            .toggle(L10n.tr("Links from other apps open in Little Window"), L10n.tr("Links from other apps open in a Little Window."), \.openExternalLinksInLittleWindow)
        case "autoHideToolbar": .toggle(L10n.tr("Hide the toolbar until you need it"), L10n.tr("The toolbar slides in when the pointer reaches the top."), \.autoHideToolbar)
        case "windowButtons":
            .menu(L10n.tr("Window buttons"), L10n.tr("Where close, minimize and maximize are. Hidden ones slide in when the pointer rests at the top. A toolbar that is shown keeps them."),
                  WindowButtonsPlace.allCases.map { Option(value: $0.rawValue, title: $0.title) }, { $0.windowButtons.rawValue }) { $0.windowButtons = WindowButtonsPlace(rawValue: $1) ?? $0.windowButtons }
        case "titleBarWait":
            .slider(L10n.tr("Title bar delay"), L10n.tr("How long the pointer rests at the top before the title bar slides in."), DesktopFloatingBar.titleWaits, step: 50, unit: " ms",
                    \.titleBarWait) { $0.titleBarWait = $1 }
        case "revealToolbarAtOnce": .toggle(L10n.tr("Show the toolbar without waiting"), L10n.tr("The hidden toolbar slides in without a pause."), \.revealToolbarAtOnce)
        case "autoHideLittleWindowToolbar":
            .toggle(L10n.tr("Hide the Little Window toolbar until you need it"), L10n.tr("The toolbar slides in when the pointer reaches the top."), \.autoHideLittleWindowToolbar)
        case "autoHidePeekToolbar":
            .toggle(L10n.tr("Hide the Peek toolbar until you need it"), L10n.tr("The Peek’s toolbar slides in when the pointer reaches the top."), \.autoHidePeekToolbar)
        case "littleWindowArchiveAfter":
            .menu(L10n.tr("Archive Little Windows after"), L10n.tr("Unused Little Windows close after this long."),
                  LittleWindowArchive.allCases.map { Option(value: $0.rawValue, title: $0.label) }, { $0.littleWindowArchiveAfter.rawValue }) { settings, value in
                settings.littleWindowArchiveAfter = LittleWindowArchive(rawValue: value) ?? settings.littleWindowArchiveAfter
            }
        case "peekOnShiftClick":
            .toggle(L10n.tr("Open a Peek window when clicking on links with Shift held"), L10n.tr("Shift-click opens a link in a Peek over the page."), \.peekOnShiftClick)
        case "peekLinksToOtherSites":
            .toggle(L10n.tr("Open a Peek window when clicking on links to other sites"), L10n.tr("Links to other sites from pinned tabs open in a Peek."), \.peekLinksToOtherSites)
        case "peekInEveryTab":
            .toggle(L10n.tr("Peek at links to other sites in every tab"), L10n.tr("Today’s tabs open other sites’ links in a Peek too."), \.peekInEveryTab)
        case "peekExpandInSourceTab":
            .toggle(L10n.tr("Ctrl-click Expand opens in the tab"), L10n.tr("Ctrl-click Expand to open the page in the tab you peeked from."), \.peekExpandInSourceTab)
        case "peekClosesOnBack":
            .toggle(L10n.tr("Go back on a Peek’s first page to close it"), L10n.tr("Back on the page a Peek opened with closes the Peek."), \.peekClosesOnBack)
        case "reuseExistingTabs":
            .toggle(L10n.tr("Reuse existing tabs"), L10n.tr("A link or address already open in this Space switches to its tab."), \.reuseExistingTabs)
        case "followSidebarOrderOnClose":
            .toggle(L10n.tr("Follow sidebar order when closing tabs"), L10n.tr("Choose whether closing a tab opens the one above or below it."), \.followSidebarOrderOnClose)
        case "reopenClosedTabCurrentSpaceOnly":
            .toggle(L10n.tr("Reopen tabs from this Space only"), L10n.tr("Ctrl+Shift+T reopens tabs from the Space you’re in."), \.reopenClosedTabCurrentSpaceOnly)
        case "reopenClosedTabKeepsSelection":
            .toggle(L10n.tr("Reopen tabs without switching to them"), L10n.tr("Ctrl+Shift+T reopens a tab without switching to it."), \.reopenClosedTabKeepsSelection)
        case "folderPreviews": .toggle(L10n.tr("Folders"), L10n.desktop("Hover a closed folder to list its tabs."), \.folderPreviews)
        case "calendarHoverPreview": .toggle(L10n.tr("Google Calendar"), "", \.calendarHoverPreview)
        case "favoritePreviews": .toggle(L10n.tr("Google Mail"), "", \.favoritePreviews)
        case "outlookCalendarPreviews": .toggle(L10n.tr("Outlook Calendar"), "", \.outlookCalendarPreviews)
        case "outlookMailPreviews": .toggle(L10n.tr("Outlook Mail"), "", \.outlookMailPreviews)
        case "recentPagesPreviews": .toggle(L10n.tr("Recent pages on Linear, Notion, and Figma"), "", \.recentPagesPreviews)
        case "notionCalendarPreviews": .toggle(L10n.tr("Notion Calendar"), "", \.notionCalendarPreviews)
        case "pullRequestPreviews": .toggle(L10n.tr("GitHub Pull Requests"), "", \.pullRequestPreviews)
        case "tabSwitcherRingsAcrossSpaces":
            .toggle(L10n.tr("Ring tabs the tab switcher brings from another Space"), L10n.tr("A tab Ctrl+Tab brings from another Space gets a ring."), \.tabSwitcherRingsAcrossSpaces)
        case "recentTabsInCurrentSpace":
            .toggle(L10n.tr("Ctrl+Tab stays in the current Space"), L10n.tr("Ctrl+Tab lists recent tabs from this Space only."), \.recentTabsInCurrentSpace)
        case "resetPinnedTabsOnLaunch":
            .toggle(L10n.tr("Reset pinned tabs when Cra opens"), L10n.tr("Pinned tabs start on their pinned page when Cra opens."), \.resetPinnedTabsOnLaunch)
        case "addressBarPlacement":
            .menu(L10n.tr("Address bar"), "", AddressBarPlacement.allCases.map { .init(value: $0.rawValue, title: $0.title, detail: $0.detail, label: L10n.tr("\($0.title): the address bar \($0.detail.lowercased())")) },
                  { $0.addressBarPlacement.rawValue }) { settings, value in AddressBarPlacement(rawValue: value).map { settings.addressBarPlacement = $0 } }
        // GeneralPage.swift's NewTabOpensTile.
        case "newTabOpens":
            .menu(L10n.tr("New tab opens"), "", [.init(value: NewTabOpens.commandBar.rawValue, title: L10n.tr("Command Bar"), detail: L10n.tr("Over the page, as in Arc"), label: L10n.tr("Command Bar: Ctrl+T opens the command bar over the page")),
                                        .init(value: NewTabOpens.homePage.rawValue, title: L10n.tr("Home Page"), detail: L10n.tr("A New Tab with search, as in Dia"), label: L10n.tr("Home Page: Ctrl+T opens a New Tab with the home page")),
                                        .init(value: NewTabOpens.webPage.rawValue, title: L10n.tr("Web Page"), detail: L10n.tr("A page or an extension’s"), label: L10n.tr("Web Page: Ctrl+T opens a new tab with your page"))],
                  { $0.newTabOpens.rawValue }) { settings, value in NewTabOpens(rawValue: value).map { settings.newTabOpens = $0 } }
        case "newTabPageAddress":
            Control(title: L10n.tr("Web page"), detail: L10n.tr("Leave it empty for an extension’s new tab page."), read: \.newTabPageAddress, write: { $0.newTabPageAddress = $1; return true }, placeholder: NewTabPage.chromeNewTab)
        case "restoreWindows": .toggle(L10n.tr("Restore windows from the last session"), L10n.tr("Reopen every window you had open when you quit."), \.restoreWindows)
        case "startOnNewTab":
            .toggle(L10n.tr("Start on a new tab"), L10n.tr("When Cra opens, it starts on a new tab instead of the tab you used last."), \.startOnNewTab)
        case "warnBeforeQuitting": .toggle(L10n.tr("Warn before quitting"), L10n.tr("Ctrl+Q asks “Quit Cra?” first."), \.warnBeforeQuitting)
        case "autoPictureInPicture":
            .toggle(L10n.tr("Enable Picture in Picture when you leave a video tab"), "", \.autoPictureInPicture)
        case "pictureInPictureTucksAway":
            .toggle(L10n.tr("Tuck Picture in Picture away at the screen’s edge"), L10n.tr("Drag it past the left or right edge. Click the strip to bring it back."), \.pictureInPictureTucksAway)
        case "autoPictureInPictureOnSpaceSwitch": .toggle(L10n.tr("Also when you switch to another space"), "", \.autoPictureInPictureOnSpaceSwitch)
        case "newTabsAtTop": .toggle(L10n.tr("New tabs at the top"), L10n.tr("A new tab goes above your other tabs instead of below them."), \.newTabsAtTop)
        case "newFoldersAtTop": .toggle(L10n.tr("New folders at the top"), L10n.tr("New folders go above your pinned tabs."), \.newFoldersAtTop)
        case "optionShiftClickOpensTabInGroup":
            .toggle(L10n.tr("Alt+Shift-click opens tab in group"), L10n.tr("Alt+Shift-click opens a link in the tab’s group, not a Peek."), \.optionShiftClickOpensTabInGroup)
        case "linksStayInPinnedFolders":
            .toggle(L10n.tr("Keep links in pinned folders"), L10n.tr("Links you open in a new tab from a pinned folder stay in that folder."), \.linksStayInPinnedFolders)
        default: nil
        }
    }
}
