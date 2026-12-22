import Foundation

/// Settings on Windows and Linux: the Mac's pages, names and words (UI/Settings), as data the interface draws. Only what
/// the desktop app does is listed: a switch with no effect would be a lie.
public enum DesktopSettings {
    public enum Page: String, CaseIterable, Codable, Sendable {
        case general, commandBar, behavior, newTabs, views, privacy, shortcuts

        public var title: String {
            switch self {
            case .general: SettingsTab.general.title
            case .commandBar: SettingsPage.commandBar.title
            case .behavior: SettingsPage.behavior.title
            case .newTabs: SettingsPage.newTabs.title
            case .views: SettingsPage.views.title
            case .privacy: SettingsTab.privacy.title
            case .shortcuts: SettingsTab.shortcuts.title
            }
        }
    }

    public struct Option: Codable, Equatable, Sendable {
        public var value: String
        public var title: String
        public init(value: String, title: String) { (self.value, self.title) = (value, title) }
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
        /// Its buttons take no press for now.
        public var busy: Bool?
        /// At the end of a row that only tells something; `failed`: in red.
        public var note: String?
        public var failed: Bool?
    }

    public struct Section: Codable, Equatable, Sendable {
        public var title: String?
        public var rows: [Row]
        /// Under the card.
        public var footnote: String?
    }

    /// `listsInUse`: the block lists' rules and how many lists they come from. `browsers`: those on this computer to import from.
    public static func sections(_ page: Page, _ settings: AppSettings, engine: (choices: [Option], value: String)? = nil,
                                listsInUse: (rules: Int, lists: Int)? = nil, browsers: [String] = [], sync: DesktopSync? = nil, home: String = NSHomeDirectory(), now: Date = Date()) -> [Section] {
        layout(page).map { title, ids in
            if ids == ["sync"] { return (sync ?? DesktopSync()).section(home: home, now: now) }
            return Section(title: title, rows: ids.compactMap { id in
                // The profile's own list (SearchEnginePicker).
                if id == "searchEngine" {
                    return engine.map { Row(id: id, title: "Search engine", detail: "What the command bar searches with.", value: $0.value, options: $0.choices) }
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
                if id == "clearData" {
                    return Row(id: id, title: "Clear browsing data", detail: "Delete history, cookies and cache.", value: "", button: "Clear…")
                }
                if id == "autoPictureInPictureOnSpaceSwitch", !settings.autoPictureInPicture { return nil }
                if id == "adBlockingLevel", !settings.blocksAdsAndTrackers { return nil }
                if id == "peekInEveryTab", !SettingsGate.peekInEveryTab.isOpen(SettingsGate.State(settings: settings)) { return nil }
                return control(id)?.row(id, settings)
            })
        }
    }

    /// `settings` with `value` in the row `id`; nil for a row or a value there isn't.
    public static func setting(_ id: String, to value: String, in settings: AppSettings) -> AppSettings? {
        guard let control = control(id) else { return nil }
        var out = settings
        return control.write(&out, value) ? out : nil
    }

    private static func layout(_ page: Page) -> [(String?, [String])] {
        switch page {
        case .general: [("Browsing", ["searchEngine", "autoArchive"]), ("Sync", ["sync"]), ("Your data", ["importData", "exportSpaces", "exportData"]), ("Quitting", ["warnBeforeQuitting"])]
        case .commandBar: [(nil, ["commandBarRecentRows", "commandBarRows", "commandBarCurrentSpaceOnly"])]
        case .behavior: [(nil, ["reuseExistingTabs", "followSidebarOrderOnClose", "reopenClosedTabCurrentSpaceOnly", "reopenClosedTabKeepsSelection",
                                "recentTabsInCurrentSpace", "resetPinnedTabsOnLaunch"]),
                         ("Videos", ["autoPictureInPicture", "autoPictureInPictureOnSpaceSwitch"])]
        case .newTabs: [(nil, ["newTabsAtTop", "newFoldersAtTop", "linksStayInPinnedFolders"])]
        case .views: [("Little Window", ["littleWindowOnOptionCommandClick", "openExternalLinksInLittleWindow", "littleWindowArchiveAfter"]),
                      ("Peek", ["peekOnShiftClick", "peekLinksToOtherSites", "peekInEveryTab", "peekExpandInSourceTab", "peekClosesOnBack"]),
                      ("Split View", ["splitMorePanes", "splitGrid", "splitStacks"])]
        case .privacy: [("Content blocking", ["blocksAdsAndTrackers", "adBlockingLevel", "blockCookieBanners", "blockLists"]),
                        ("Connection security", ["httpsOnly"]), ("Data", ["clearData"])]
        case .shortcuts: []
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

        func row(_ id: String, _ settings: AppSettings) -> Row {
            Row(id: id, title: title, detail: explain?(settings) ?? detail, value: read(settings), options: options)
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
        case "autoArchive":
            .menu("Archive tabs after", "Tabs you haven’t used for this long leave the sidebar for the Archive.",
                  AutoArchiveThreshold.allCases.map { Option(value: $0.rawValue, title: $0.label) } + [Option(value: "never", title: "Never")],
                  { settings in
                      if case .after(let threshold) = settings.autoArchive(profileID: nil) { threshold.rawValue } else { "never" }
                  }) { settings, value in
                settings.setAutoArchive(AutoArchiveThreshold(rawValue: value).map(AutoArchiveChoice.after) ?? .never, profileID: nil, otherProfiles: [])
            }
        case "commandBarRecentRows":
            .menu("Recent tabs", "Recent tabs listed before you type.", numbers(CommandBarRowWindow.recentRowChoices) + [Option(value: "0", title: "None")],
                  { String($0.commandBarRecentRows) }) { $0.commandBarRecentRows = Int($1) ?? $0.commandBarRecentRows }
        case "commandBarRows":
            .menu("Results", "Results listed as you type.", numbers(CommandBarRowWindow.rowChoices),
                  { String($0.commandBarRows) }) { $0.commandBarRows = Int($1) ?? $0.commandBarRows }
        case "commandBarCurrentSpaceOnly": .toggle("Only this space’s tabs", "Find open tabs in this space only.", \.commandBarCurrentSpaceOnly)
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
        case "warnBeforeQuitting": .toggle("Warn before quitting", "Ctrl+Q asks “Quit Cra?” first.", \.warnBeforeQuitting)
        case "autoPictureInPicture":
            .toggle("Enable Picture in Picture when you leave a video tab", "", \.autoPictureInPicture)
        case "autoPictureInPictureOnSpaceSwitch": .toggle("Also when you switch to another space", "", \.autoPictureInPictureOnSpaceSwitch)
        case "newTabsAtTop": .toggle("New tabs at the top", "A new tab goes above your other tabs instead of below them.", \.newTabsAtTop)
        case "newFoldersAtTop": .toggle("New folders at the top", "New folders go above your pinned tabs.", \.newFoldersAtTop)
        case "linksStayInPinnedFolders":
            .toggle("Keep links in pinned folders", "Links you open in a new tab from a pinned folder stay in that folder.", \.linksStayInPinnedFolders)
        default: nil
        }
    }
}
