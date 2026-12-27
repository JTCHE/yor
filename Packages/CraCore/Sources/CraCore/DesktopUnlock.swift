import Foundation

/// Opening a locked space on Windows and Linux (SpaceLockPrompt on the Mac): the system asks for the password of who is signed in,
/// and Yor only hears whether it was right. A space gets its lock on a Mac and comes here with the sync.
public enum DesktopUnlock {
    public enum Answer: String, Equatable, Sendable {
        /// The person proved it's them, or their account has no password to ask for (SpaceLock.opensUnasked).
        case opened = "yes"
        /// A wrong password, or the window closed.
        case refused = "no"
        /// Nothing here can ask: the space stays locked, and the person hears what else opens it.
        case cannotAsk = "failed"
    }

    #if DEBUG
    /// What a test answers in place of a person, on a data folder of its own. A released Yor doesn't have it: it always asks the system.
    public static func testAnswer(_ environment: [String: String]) -> Answer? {
        environment["CRA_DATA_DIR"] == nil ? nil : environment["CRA_TEST_UNLOCK"].flatMap(Answer.init)
    }
    #endif

    // MARK: Behind the lock

    /// What a command does with a locked space in front (AppDelegate.waitsForUnlock, lockedSpaceForPage).
    public enum Command: Sendable {
        case runs
        /// It would put something in the space, or reset its tabs: nothing happens.
        case waits
        /// It opens a page: the password first.
        case asks
    }

    /// `liveFolder`: the command is a live folder plugin's. `hasMeeting`: there is one to join.
    public static func command(_ id: String, liveFolder: Bool, hasMeeting: Bool) -> Command {
        if liveFolder || SpaceLockCommand.waitForUnlock.contains(id) { return .waits }
        return SpaceLockCommand.asksToUnlock.contains(id) && (id != "joinNextMeeting" || hasMeeting) ? .asks : .runs
    }

    /// The space a Little Window was opened from, whose lock hides it too (AppDelegate.originSpace): its link's tab's, else that of the
    /// Little Window it came from, else the one asked for, else the one in use. None for another application's link, nor while that space
    /// is locked: the page isn't one of its own.
    public static func origin(outside: Bool, tab: UUID?, opener: UUID?, asked: UUID?, inUse: UUID, isLocked: (UUID) -> Bool) -> UUID? {
        guard !outside else { return nil }
        let space = tab ?? opener ?? asked ?? inUse
        return isLocked(space) ? nil : space
    }

    // MARK: Linux, by polkit

    /// Ours, with the package's file of it (desktop/linux/packages/com.yorbrowser.yor.policy): the person's own password, whoever they are.
    public static let action = "com.yorbrowser.yor.unlock-space"

    /// When this process started, in /proc/self/stat: with its number, what tells it from a later one. Its name, in brackets, can
    /// hold anything.
    public static func startTime(stat: String) -> String? {
        guard let end = stat.lastIndex(of: ")") else { return nil }
        let fields = stat[stat.index(after: end)...].split(separator: " ")
        return fields.count > 19 && fields[19].allSatisfy(\.isNumber) ? String(fields[19]) : nil
    }

    public static func pkcheck(process: Int32, start: String, user: UInt32) -> [String] {
        ["--action-id", action, "--process", "\(process),\(start),\(user)", "--allow-user-interaction"]
    }
    /// pkcheck(1)'s. Nil: polkit doesn't know our action, as from the AppImage or the plain folder, or isn't there.
    public static func pkcheck(ended status: Int32) -> Answer? {
        switch status {
        case 0: .opened
        case 1, 3: .refused
        case 2: .cannotAsk  // no window to ask with
        default: nil
        }
    }

    /// Then an administrator's password, for a program that does nothing.
    public static let pkexec = ["/usr/bin/true"]
    /// pkexec(1)'s: 126 for a window closed, 127 for no window or no right.
    public static func pkexec(ended status: Int32) -> Answer { status == 0 ? .opened : status == 126 ? .refused : .cannotAsk }

    // MARK: When it locks again

    /// The computer slept: the clock that stops then fell behind the one that doesn't, since they were last compared.
    public static func slept(behind: Duration, before: Duration) -> Bool { behind - before > .seconds(2) }

    /// Something was just opened in a locked space (a link from another application, a page from the command bar): it can't be seen, so
    /// the person is asked. Not for a tab that was there, nor an empty one.
    public static func asksFor(opened: Date, empty: Bool, now: Date) -> Bool { !empty && abs(now.timeIntervalSince(opened)) < 5 }
}

extension DesktopDialog {
    /// Nothing here can ask who it is.
    public static func cannotUnlock(_ space: String) -> DesktopDialog {
        .init(title: L10n.tr("Your computer can’t ask for your password right now."),
              message: L10n.tr("“\(space)” stays locked, and its tabs are kept. Try again later, or choose Remove Space Lock on the Mac that locked it: once synced, it opens here too."), strong: space)
    }
}
