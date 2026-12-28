import Foundation

/// Settings' search (SettingsSearch, Discussion #1089) over the rows this app has.
extension DesktopSettings {
    /// A row the query finds, and where a press on it goes.
    public struct Found: Encodable, Equatable, Sendable {
        /// Its tab's glyph.
        public var tab: String
        public var title: String
        /// "Tabs & Links ▸ Views ▸ Peek".
        public var trail: String
        public var detail: String
        public var page: Page
        /// The row to light there: its own, or the one it hangs on while it is hidden. None: the page alone.
        public var row: String?
    }

    /// The row a hidden one hangs on (SettingsGate.parent), and that row's page when it is another.
    private static let parents: [String: (row: String, page: Page?)] = [
        "toolbarShowsFullURL": ("addressBarPlacement", .general), "newTabPageAddress": ("newTabOpens", nil), "peekInEveryTab": ("peekLinksToOtherSites", nil),
        "autoPictureInPictureOnSpaceSwitch": ("autoPictureInPicture", nil), "adBlockingLevel": ("blocksAdsAndTrackers", nil), "sidebarCloseDirection": ("followSidebarOrderOnClose", nil),
        "nowPlayingTint": ("sidebarPlayer", nil), "nowPlayingStyle": ("sidebarPlayer", nil), "nowPlayingArtworkGradient": ("sidebarPlayer", nil), "lightWebsites": ("darkenWebsites", nil), "siteIconsOnFolders": ("folderCards", nil), "tabSleepAfter": ("tabSleepTimerEnabled", nil), "tabSleepMemoryLevel": ("tabSleepForMemory", nil), "titleBarWait": ("windowButtons", nil),
    ]

    /// `settings` with every row that hangs on another in sight, for the search to look through.
    public static func unfolded(_ settings: AppSettings) -> AppSettings {
        var all = settings
        all.addressBarPlacement = .toolbar
        all.newTabOpens = .webPage
        all.peekLinksToOtherSites = true
        all.autoPictureInPicture = true
        all.blocksAdsAndTrackers = true
        all.followSidebarOrderOnClose = true
        all.sidebarPlayer = true
        all.edgeToEdgeContent = true
        all.autoHideToolbar = true
        all.windowButtons = .hidden
        all.darkenWebsites = true
        all.folderCards = true
        all.tabSleepTimerEnabled = true
        if !all.tabSleepForMemory { all.tabSleepForMemory = true }
        return all
    }

    /// - Parameters:
    ///   - all: a page's sections with `unfolded` settings.
    ///   - shown: the same page's as it is.
    public static func search(_ query: String, fullName: String = "", all: (Page) -> [Section], shown: (Page) -> [Section]) -> [Found] {
        var rows: [String: (page: Page, id: String?)] = [:], entries: [SettingsEntry] = []
        func add(_ page: Page, section: String, title: String, detail: String, id: String?) {
            let entry = SettingsEntry(tab: page.tab, page: page.listed, section: section, title: title, detail: detail, marked: true)
            entries.append(entry)
            rows["\(entry.place.name)/\(title)"] = rows["\(entry.place.name)/\(title)"] ?? (page, id)
        }
        for page in Page.allCases {
            for section in all(page) {
                for row in section.rows { add(page, section: section.title ?? "", title: row.title, detail: row.detail, id: row.id) }
            }
            if page == .extensions { for title in [L10n.tr("Add Unpacked Extension…"), L10n.tr("Install from .crx File…"), L10n.tr("Open Chrome’s Extension Manager")] { add(page, section: "", title: title, detail: "", id: nil) } }
            // The sites Tab searches, under the search engine.
            if page == .profiles { add(page, section: "", title: L10n.tr("Site shortcuts"), detail: "", id: "searchEngine") }
            // Its commands have a search of their own.
            if page == .shortcuts { for title in [L10n.tr("Reset Shortcut to Default"), L10n.tr("Reset All Shortcuts"), L10n.tr("Priority")] { add(page, section: "", title: title, detail: "", id: nil) } }
        }
        return SettingsSearch.results(for: query, in: entries).compactMap { entry in
            guard let (page, id) = rows["\(entry.place.name)/\(entry.title)"] else { return nil }
            var found = Found(tab: entry.tab.rawValue, title: entry.title, trail: entry.trail(fullName: fullName), detail: entry.detail, page: page, row: id)
            if let id, !shown(page).contains(where: { $0.rows.contains { $0.id == id } }) {
                let parent = parents[id]
                (found.page, found.row) = (parent?.page ?? page, parent?.row)
            }
            return found
        }
    }
}
