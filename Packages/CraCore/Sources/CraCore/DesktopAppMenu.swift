import Foundation

/// The menu of the "⋯" button on Windows and Linux, which have no menu bar: the commands of the app itself, in the Mac's words.
public enum DesktopAppMenu {
    public struct Item: Equatable, Sendable {
        /// A command's id (KeyBindings), or `quit`.
        public let action: String
        public let title: String
    }

    /// Not a command of the key bindings: Ctrl+Q asks first.
    public static let quit = "quit"

    public static let groups: [[Item]] = [
        [.init(action: "newTab", title: L10n.tr("New Tab")), .init(action: "newWindow", title: L10n.tr("New Window")),
         .init(action: "newIncognitoWindow", title: L10n.tr("New Incognito Window"))],
        [.init(action: "openLibrary", title: L10n.tr("Library")), .init(action: "manageExtensions", title: L10n.tr("Extensions")),
         .init(action: "settings", title: L10n.tr("Settings…"))],
        [.init(action: quit, title: L10n.tr("Quit Cra"))],
    ]
}
