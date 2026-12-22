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
        [.init(action: "newTab", title: "New Tab"), .init(action: "newWindow", title: "New Window"),
         .init(action: "newIncognitoWindow", title: "New Incognito Window")],
        [.init(action: "openLibrary", title: "Library"), .init(action: "manageExtensions", title: "Extensions"),
         .init(action: "settings", title: "Settings…")],
        // The Mac has them in its app menu (AppMenu).
        [.init(action: "importData"), .init(action: "checkForUpdates")],
        [.init(title: "File", under: rows(FileMenu.sections)), .init(title: "Edit", under: edit), .init(title: "View", under: view),
         .init(title: "Spaces", under: rows([["newSpace", "editTheme", "renameSpace", "changeProfile", "deleteSpace"], ["nextSpace", "previousSpace"], ["manageSpaces"]])),
         .init(title: "Tabs", under: rows(TabsMenu.sections)),
         .init(title: "Archive", under: rows([["goBack", "goForward"], ["viewArchive", "showArchive", "clearArchive"]])),
         .init(title: "Window", under: windowMenu), .init(title: "Help", under: help)],
        [.init(action: quit, title: "Quit Cra")],
    ]

    private static let edit: [[Item]] = [
        rows([["copyURL", "copyURLMarkdown", "copyURLQuote", "pasteAndGo"]])[0],
        [.init(title: "Find", under: rows([["find", "findNext", "findPrevious", "useSelectionForFind", "jumpToSelection"]]))],
    ]
    private static let view: [[Item]] = [
        [.init(title: "Appearance", under: [[.init(title: "Websites will use:")] + WebsiteAppearance.allCases.map { .init(action: $0.actionID, title: $0.title) }])],
    ] + rows([
        ["toggleSidebar", "toggleToolbar", "collapsePinned"], ["stop", "reload", "hardReload", "clearCookies", "clearCache", "clearSiteData"],
        ["resetZoom", "zoomIn", "zoomOut"], ["pictureInPicture", "cast"],
        ["addSplitView", "addRightSplit", "addBottomSplit", "closeSplitPane", "separateFromSplit", "expandSplitPane", "flipSplitOrientation"],
    ]) + [
        [.init(title: "Developer", under: rows([["viewSource", "devTools", "inspectElement", "jsConsole"]]))],
        [.init(action: "fullScreenWindow", title: "Enter Full Screen")],
    ]
    private static let windowMenu: [[Item]] = [
        [.init(action: "stayOnTop"), .init(action: "minimizeWindow", title: "Minimize Window"), .init(action: "zoomWindow", title: "Zoom")],
    ] + rows([["openLibrary", "viewDownloads", "viewMedia", "viewBoosts"], ["littleWindowOpenInMenu", "closeLittleWindows"]])
    private static let help: [[Item]] = [
        [.init(action: "essentialShortcuts")] + HelpMenuLinks.all.map { $0.url == nil ? .init(action: "releaseNotes", title: $0.title) : .init(title: $0.title, url: $0.url) },
        [.init(title: "Troubleshooting", under: rows([["taskManager"]]))],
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
