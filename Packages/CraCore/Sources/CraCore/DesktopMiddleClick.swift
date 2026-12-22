/// The middle button on a tab in the sidebar, on Windows and Linux: one that is kept is closed and stays in its place, any
/// other goes. The Mac archives a pinned tab that isn't the open one (MainWindowController.middleClickClose); asked for here
/// by a person who lost pins that way.
public enum DesktopMiddleClick: Equatable, Sendable {
    /// Its page is closed, and its row stays.
    case unload
    /// A Today tab: it leaves the sidebar.
    case close
    /// Kept, with no page to close.
    case nothing

    /// `kept`: a favorite or a pinned tab, in a folder or not. `open`: it is the one shown, or its page is loaded.
    public static func on(kept: Bool, open: Bool) -> Self { !kept ? .close : open ? .unload : .nothing }
}
