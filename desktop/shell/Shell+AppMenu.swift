import CraCore
import Foundation

/// The "⋯" button's menu (DesktopAppMenu), with each command's keys and whether it would do something now.
struct AppMenuRow: Encodable {
    /// None: a menu, a page, or a line that only says something.
    var action: String?
    var title: String
    var url: String?
    var keys: String?
    var on: Bool?
    var off: Bool?
    var under: [[AppMenuRow]]?
}

extension Shell {
    var appMenu: [[AppMenuRow]] {
        let facts = tabsMenuFacts
        return rows(DesktopAppMenu.shown(has: offers), facts)
    }

    private func rows(_ groups: [[DesktopAppMenu.Item]], _ facts: TabsMenu.Facts) -> [[AppMenuRow]] {
        groups.map { group in
            group.map { item in
                var under = rows(item.under, facts)
                // SpacesMenu's list, before its last row.
                if item.title == L10n.tr("Spaces"), !under.isEmpty, !facts.isStandalone { under.insert(spaceRows, at: under.count - 1) }
                return row(item, facts, under: under)
            }
        }
    }

    private func row(_ item: DesktopAppMenu.Item, _ facts: TabsMenu.Facts, under: [[AppMenuRow]]) -> AppMenuRow {
        let id = item.action, state = TabsMenu.decides(id) ? TabsMenu.state(of: id, facts) : nil
        var title = L10n.lookup(state?.title ?? item.title ?? bindings.action(id)?.name ?? id)
        if id == "fullScreenWindow", store.window(window).fullScreen { title = L10n.tr("Exit Full Screen") }
        if id == "readerMode", readPage != nil { title = L10n.tr("Hide Reader") }
        if id == "toggleDeveloperMode" { title = store.settings.isDeveloperMode(url: shownURL) ? L10n.tr("Turn off Developer Mode for this Site") : L10n.tr("Turn on Developer Mode for this Site") }
        let dimmed = state?.enabled == false || Self.ofSpaces.contains(id) && facts.isStandalone || Self.ofPage.contains(id) && shownPage == nil || id == "toggleDarkWebsiteForSite" && !offersDarkSite
            || id == "goBack" && !navigation.back || id == "goForward" && !navigation.forward
        let checked = id == store.settings.websiteAppearance.actionID || id == "stayOnTop" && staysOnTop || id == "toggleDarkWebsites" && store.settings.darkenWebsites
            || id == "toggleDarkWebsiteForSite" && offersDarkSite && store.settings.darkensSite(url: shownURL)
        return AppMenuRow(action: id.isEmpty ? nil : id, title: title, url: item.url, keys: (id == DesktopAppMenu.quit ? quitKeys : shortcut(id))?.display,
                          on: checked ? true : nil, off: dimmed ? true : nil, under: under.isEmpty ? nil : under)
    }

    private var navigation: PageNav { shownPage.flatMap { pageNavs[$0] } ?? PageNav() }

    private var spaceRows: [AppMenuRow] {
        store.orderedSpaces.enumerated().map { n, space in
            AppMenuRow(action: "space\(n + 1)", title: space.title, keys: shortcut("space\(n + 1)")?.display, on: space.id == store.focusedSpaceID ? true : nil)
        }
    }

    /// AppDelegate.validateMenuItem: what a Blank or an incognito window has no space for.
    private static let ofSpaces: Set<String> = ["editTheme", "renameSpace", "deleteSpace", "nextSpace", "previousSpace", "manageSpaces", "changeProfile"]
    private static let ofPage: Set<String> = [
        "copyURL", "copyURLMarkdown", "copyURLQuote", "find", "findNext", "findPrevious", "useSelectionForFind", "jumpToSelection", "stop", "reload", "hardReload",
        "clearCookies", "clearCache", "clearSiteData", "resetZoom", "zoomIn", "zoomOut", "installApp", "toggleDeveloperMode", "readerMode", "pictureInPicture", "cast", "viewSource", "devTools", "inspectElement",
        "jsConsole", "savePageAs", "print", "share", "capturePage", "captureFullPage", "capturePortrait",
    ]

    /// MainWindowController.tabsMenuFacts.
    private var tabsMenuFacts: TabsMenu.Facts {
        let selected = store.selectedTabID, space = store.focusedSpaceID
        let selection: TabsMenu.Facts.Selection = switch selected.flatMap({ store.rootContainer(of: $0) }) {
        case .favorites: .favorite
        case .pinned: .pinned
        case .today: .today
        case nil: .none
        }
        return .init(selection: selection, tabs: store.visibleTabCount(in: space, upTo: 2, window: window, including: selected),
                     clearableToday: store.todayHasClearable(playing: audible, windowID: window), resettablePinned: !pinnedTabsAway.isEmpty,
                     window: store.isBlank(window: window) ? .blank : incognito ? .incognito : .normal, makingSpace: makingSpace, cards: store.settings.folderCards)
    }
}

private extension TabsMenu.Facts { var isStandalone: Bool { window != .normal } }
