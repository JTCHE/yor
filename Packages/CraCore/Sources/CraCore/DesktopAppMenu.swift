import Foundation

/// The menu of the "⋯" button on Windows and Linux, which have no menu bar: the commands of the app itself, then the Mac's menus
/// (AppDelegate.buildMenus) with what this app has of them, in the Mac's words and order.
public enum DesktopAppMenu {
    public struct Item: Equatable, Sendable {
        /// A command's id (KeyBindings), or one of the window's own below; empty: a menu, or a line that only says something.
        public var action: String
        /// Nil: the command's name.
        public var title: String?
        /// A page it opens in a tab.
        public var url: String?
        public var under: [[Item]] = []

        public init(action: String = "", title: String? = nil, url: String? = nil, under: [[Item]] = []) {
            (self.action, self.title, self.url, self.under) = (action, title, url, under)
        }
    }

    /// Not a command of the key bindings: Ctrl+Q asks first.
    public static let quit = "quit"
    /// The engine's, for its window.
    public static let window = ["fullScreenWindow", "minimizeWindow", "zoomWindow"]

    private static func rows(_ sections: [[String]]) -> [[Item]] { sections.map { $0.map { Item(action: $0) } } }

    public static let groups: [[Item]] = [
        [.init(action: "newTab", title: L10n.tr("New Tab")), .init(action: "newWindow", title: L10n.tr("New Window")),
         .init(action: "newIncognitoWindow", title: L10n.tr("New Incognito Window"))],
        [.init(action: "openLibrary", title: L10n.tr("Library")), .init(action: "manageExtensions", title: L10n.tr("Extensions")),
         .init(action: "settings", title: L10n.tr("Settings…"))],
        // The Mac has them in its app menu (AppMenu).
        [.init(action: "shareCra"), .init(action: "importData"), .init(action: "connectAgent"), .init(action: "checkForUpdates")],
        [.init(title: L10n.tr("File"), under: rows(FileMenu.sections)), .init(title: L10n.lookup(L10n.key("Edit menu"), english: "Edit"), under: edit), .init(title: L10n.tr("View"), under: view),
         .init(title: L10n.tr("Spaces"), under: rows([["newSpace", "editTheme", "renameSpace", "changeProfile", "deleteSpace"], ["nextSpace", "previousSpace"], ["manageSpaces"]])),
         .init(title: L10n.tr("Tabs"), under: rows(TabsMenu.sections)),
         .init(title: L10n.tr("Archive"), under: rows([["goBack", "goForward"], ["viewArchive", "showArchive", "clearArchive"]])),
         .init(title: L10n.tr("Window"), under: windowMenu), .init(title: L10n.tr("Help"), under: help)],
        [.init(action: quit, title: L10n.tr("Quit Cra"))],
    ]

    private static let edit: [[Item]] = [
        rows([["copyURL", "copyURLMarkdown", "copyURLQuote", "pasteAndGo"]])[0],
        [.init(title: L10n.tr("Find"), under: rows([["find", "findNext", "findPrevious", "useSelectionForFind", "jumpToSelection"]]))],
    ]
    private static let view: [[Item]] = [
        [.init(title: L10n.tr("Appearance"), under: [[.init(title: L10n.tr("Websites will use:"))] + WebsiteAppearance.allCases.map { .init(action: $0.actionID, title: $0.title) }, [.init(action: "toggleDarkWebsites"), .init(action: "toggleDarkWebsiteForSite")]])],
    ] + rows([
        ["toggleSidebar", "toggleToolbar", "collapsePinned"], ["stop", "reload", "hardReload", "clearCookies", "clearCache", "clearSiteData"],
        ["resetZoom", "zoomIn", "zoomOut"], ["readerMode"], ["pictureInPicture", "cast"],
        ["addSplitView", "addRightSplit", "addBottomSplit", "closeSplitPane", "separateFromSplit", "expandSplitPane", "flipSplitOrientation"],
    ]) + [
        [.init(title: L10n.tr("Developer"), under: rows([["viewSource", "devTools", "inspectElement", "jsConsole"], ["toggleDeveloperMode"]]))],
        [.init(action: "fullScreenWindow", title: L10n.tr("Enter Full Screen"))],
    ]
    private static let windowMenu: [[Item]] = [
        [.init(action: "stayOnTop"), .init(action: "minimizeWindow", title: L10n.tr("Minimize Window")), .init(action: "zoomWindow", title: L10n.tr("Zoom"))],
    ] + rows([["openLibrary", "viewDownloads", "viewMedia", "viewBoosts"], ["littleWindowOpenInMenu", "closeLittleWindows"]])
    private static let help: [[Item]] = [
        [.init(action: "essentialShortcuts")] + DesktopLinks.help.map { $0.url == nil ? .init(action: "releaseNotes", title: $0.title) : .init(title: $0.title, url: $0.url) },
        [.init(title: L10n.tr("Troubleshooting"), under: [[.init(action: "exportDiagnostics", title: L10n.tr("Export Diagnostics…"))]] + rows([["taskManager", "revealData", "copyAppInfo"]]))],
    ]

    /// The groups without the commands this app doesn't have, nor a menu or a group left empty.
    public static func shown(has: (String) -> Bool) -> [[Item]] { trimmed(groups, has) }

    private static func trimmed(_ groups: [[Item]], _ has: (String) -> Bool) -> [[Item]] {
        groups.map { group in
            group.compactMap { item in
                if !item.under.isEmpty {
                    let under = trimmed(item.under, has)
                    return under.isEmpty ? nil : Item(title: item.title, under: under)
                }
                return item.action.isEmpty || item.action == quit || window.contains(item.action) || has(item.action) ? item : nil
            }
        }.filter { !$0.isEmpty }
    }
}
