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
        [.init(action: "newTab", title: "New Tab"), .init(action: "newWindow", title: "New Window"),
         .init(action: "newIncognitoWindow", title: "New Incognito Window")],
        [.init(action: "openLibrary", title: "Library"), .init(action: "manageExtensions", title: "Extensions"),
         .init(action: "settings", title: "Settings…")],
        [.init(action: quit, title: "Quit Cra")],
    ]
}
