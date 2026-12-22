import Foundation

/// The rows of Help ▸ Essential Keyboard Shortcuts: Arc's five, with Cra's action for each.
public enum EssentialShortcuts {
    public static let rows: [(action: String, title: String, detail: String)] = [
        ("newTab", L10n.tr("Open a New Tab"), L10n.tr("Open the Command Bar to create a new tab")),
        ("recentTab", L10n.tr("Switch to a Recent Tab"), L10n.tr("Hold this to quickly switch between recent tabs")),
        ("copyURL", L10n.tr("Copy Page URL"), L10n.tr("Copy the current tab's URL without trackers")),
        ("addSplitView", L10n.tr("Add Split View"), L10n.tr("View multiple websites side-by-side")),
        ("newLittleWindow", L10n.tr("Open Little Window"), L10n.tr("Use a smaller browser window for quick searches")),
    ]
}
