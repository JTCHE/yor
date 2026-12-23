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
    /// The Edit menu's own, which the engine runs on the shown page: what AppKit gives the Mac's (std), and the keys Chromium has for each.
    public static let editing: [(action: String, title: String, keys: DesktopKeys.Press?)] = [
        ("undo", L10n.tr("Undo"), .init(key: "z", ctrl: true)), ("redo", L10n.tr("Redo"), .init(key: "z", ctrl: true, shift: true)), ("cut", L10n.tr("Cut"), .init(key: "x", ctrl: true)), ("copy", L10n.tr("Copy"), .init(key: "c", ctrl: true)),
        ("paste", L10n.tr("Paste"), .init(key: "v", ctrl: true)), ("pasteAndMatchStyle", L10n.tr("Paste and Match Style"), .init(key: "v", ctrl: true, shift: true)), ("delete", L10n.tr("Delete"), nil),
        ("selectAll", L10n.tr("Select All"), .init(key: "a", ctrl: true)),
    ]
    public static func edits(_ action: String) -> Bool { editing.contains { $0.action == action } }
    /// Settings ▸ About, for the Mac's About panel.
    public static let about = "about"

    private static func rows(_ sections: [[String]]) -> [[Item]] { sections.map { $0.map { Item(action: $0) } } }

    public static let groups: [[Item]] = [
        [.init(action: "newTab", title: L10n.tr("New Tab")), .init(action: "newWindow", title: L10n.tr("New Window")),
         .init(action: "newIncognitoWindow", title: L10n.tr("New Incognito Window"))],
        [.init(action: "openLibrary", title: L10n.tr("Library")), .init(title: L10n.tr("Extensions"), under: extensions),
         .init(action: "settings", title: L10n.tr("Settings…"))],
        // The Mac has them in its app menu.
        AppMenu.sections.joined().filter { $0 != "settings" }.map { .init(action: $0) },
        [.init(title: L10n.tr("File"), under: rows(FileMenu.sections)), .init(title: L10n.lookup(L10n.key("Edit menu"), english: "Edit"), under: edit), .init(title: L10n.tr("View"), under: view),
         .init(title: L10n.tr("Spaces"), under: rows([["newSpace", "editTheme", "renameSpace", "changeProfile", "deleteSpace"], ["nextSpace", "previousSpace"], ["manageSpaces"]])),
         .init(title: L10n.tr("Tabs"), under: rows(TabsMenu.sections)),
         .init(title: L10n.tr("Archive"), under: rows([["goBack", "goForward"], ["viewArchive", "showArchive", "clearArchive"]])),
         .init(title: L10n.tr("Window"), under: windowMenu), .init(title: L10n.tr("Help"), under: help)],
        [.init(action: quit, title: L10n.tr("Quit Cra"))],
    ]

    /// ExtensionsMenu's last rows; the shell puts the extensions before them and Pin Extensions… after.
    private static let extensions: [[Item]] = [[.init(title: L10n.tr("Add Extension…"), url: DesktopExtensions.webStore), .init(action: "manageExtensions", title: L10n.tr("Manage Extensions…"))]]
    private static func edits(_ actions: String...) -> [Item] { editing.filter { actions.contains($0.action) }.map { .init(action: $0.action, title: $0.title) } }
    private static let edit: [[Item]] = [
        edits("undo", "redo"),
        edits("cut", "copy") + rows([["copyURL", "copyURLMarkdown", "copyURLQuote", "pasteAndGo"]])[0] + edits("paste", "pasteAndMatchStyle", "delete", "selectAll"),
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
    ] + rows([["openLibrary", "viewDownloads", "viewEasels", "viewMedia", "viewBoosts"], ["littleWindowOpenInMenu", "closeLittleWindows"]])
    private static let help: [[Item]] = [
        [.init(action: "essentialShortcuts")] + DesktopLinks.help.map { $0.url == nil ? .init(action: "releaseNotes", title: $0.title) : .init(title: $0.title, url: $0.url) },
        [.init(title: L10n.tr("Troubleshooting"), under: [[.init(action: "exportDiagnostics", title: L10n.tr("Export Diagnostics…"))]] + rows([["taskManager", "revealData", "copyAppInfo"]]))],
        // In Help, as Windows' and Linux's programs have it.
        [.init(action: about, title: L10n.tr("About Cra"))],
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
                return item.action.isEmpty || item.action == quit || item.action == about || edits(item.action) || window.contains(item.action) || has(item.action) ? item : nil
            }
        }.filter { !$0.isEmpty }
    }
}
