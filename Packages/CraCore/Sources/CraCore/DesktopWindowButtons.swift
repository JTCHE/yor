import Foundation

/// How a window's close, minimise and zoom buttons look on Windows and Linux: the one place that decides it. Linux keeps the
/// Mac's circles; Windows has its own, at the top right, in a strip above the page.
public enum DesktopWindowButtons: String, Codable, Sendable, CaseIterable {
    case circles, windows

    /// `asked` (CRA_WINDOW_BUTTONS) names the other look, to test it anywhere.
    public static func look(onWindows: Bool, asked: String? = nil) -> Self {
        asked.flatMap(Self.init) ?? (onWindows ? .windows : .circles)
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
    /// The toolbar is a row over the whole window, which ends with Windows' buttons. A page alone then has no bar of its own.
    public let row: Bool

    public init(toolbarShown: Bool, splitShown: Bool, buttons: DesktopWindowButtons = .circles) {
        row = Self.row(toolbarShown: toolbarShown, buttons: buttons)
        address = !toolbarShown
        navigation = SidebarHeaderLayout.titleRowButtons(toolbarShown: toolbarShown, splitShown: splitShown, developerMode: false) == .navigation
    }

    public static func row(toolbarShown: Bool, buttons: DesktopWindowButtons) -> Bool { toolbarShown && buttons == .windows }
}
