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

    /// Whether the sidebar has the buttons at its top, hidden or not, and the page the room of their strip. A toolbar has them at
    /// its end, a window with no sidebar where they always were, and one that fills the screen has none.
    public static func areInSidebar(_ settings: AppSettings, titled: Bool, hasSidebar: Bool) -> Bool {
        settings.windowButtons == .sidebar && !settings.showToolbar && titled && hasSidebar
    }
}

/// Settings ▸ Design ▸ "Window buttons": where the window's buttons are on Windows and Linux while no toolbar has them.
public enum WindowButtonsPlace: String, Codable, Sendable, CaseIterable {
    /// In a strip above the page, at the window's top right.
    case top
    /// That strip, over the page only while the pointer rests at the window's top.
    case hidden
    /// At the sidebar's top, coming and going with it.
    case sidebar

    public var title: String {
        switch self {
        case .top: L10n.tr("At the top right")
        case .hidden: L10n.tr("Hidden until you need them")
        case .sidebar: L10n.tr("In the sidebar")
        }
    }

    /// What a file says that was written while the second was a switch of its own, `autoHideTitleBar`.
    init(before decoder: any Decoder) {
        enum Key: String, CodingKey { case autoHideTitleBar }
        let hides = try? decoder.container(keyedBy: Key.self).decodeIfPresent(Bool.self, forKey: .autoHideTitleBar)
        self = hides == true ? .hidden : .top
    }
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
