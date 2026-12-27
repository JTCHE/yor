import Foundation

/// A sidebar that couldn't be read is back as it was before at once, so that quitting loses nothing; then the Mac's question
/// (AppDelegate's offerSidebarRecovery) stands over the first window, for who would rather start over.
extension DesktopDialog {
    /// Start Fresh isn't what Escape presses, as it is on the Mac: here the sidebar is already back, and stays with any other answer.
    public static var restoredSidebar: DesktopDialog {
        .init(title: L10n.tr("Restore your sidebar?"),
              message: L10n.tr("Cra couldn’t read your spaces and tabs. You can restore the previous backup or start fresh. The backup will be kept either way."),
              actions: [DialogAction(L10n.tr("Restore")), DialogAction(L10n.tr("Start Fresh"), role: .secondary)])
    }
}

public enum DesktopSidebarRecovery {
    /// The one answer that lets the restored sidebar go. A folder shared with other computers would take the empty one to them:
    /// not asked there.
    public static func startsFresh(answer: Int?) -> Bool { answer == 1 }
    public static func asks(restored: Bool, syncs: Bool) -> Bool { restored && !syncs }
}
