import Foundation

/// How a window's close, minimise and zoom buttons look on Windows and Linux: the one place that decides it. Both have
/// Windows', at the top right, in a strip above the page; the Mac's circles, at the left, are there to be asked for.
public enum DesktopWindowButtons: String, Codable, Sendable, CaseIterable {
    case circles, windows

    /// `asked`: CRA_WINDOW_BUTTONS.
    public static func look(asked: String? = nil) -> Self {
        asked.flatMap(Self.init) ?? .windows
    }

    /// Windows 11's caption button.
    public static let width: Double = 46
    public static let height: Double = 32
}

/// What the top of the desktop's sidebar leaves to the bar above the page, so that nothing is there twice (the Mac's
/// SidebarView.apply).
public struct DesktopSidebarTop: Equatable, Sendable {
    /// The address field.
    public let address: Bool
    /// ← → ↻.
    public let navigation: Bool
    /// The ⌄ after ↻, whose menu sets how a Developer Mode site refreshes.
    public let refreshMenu: Bool

    public init(toolbarShown: Bool, splitShown: Bool, developer: Bool = false) {
        address = !toolbarShown
        refreshMenu = developer
        navigation = SidebarHeaderLayout.titleRowButtons(toolbarShown: toolbarShown, splitShown: splitShown, developerMode: developer) != .toggleOnly
    }
}
