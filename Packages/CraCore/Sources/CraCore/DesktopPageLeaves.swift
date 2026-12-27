import Foundation

/// The pages asked "Leave site?" on Windows and Linux before what the user closed goes (TabCloseQuestion, PeekCloseQuestion).
/// The engine runs each page's beforeunload, shows Chrome's own question when the page wants one, and gives up on a page
/// that doesn't answer, so there is no clock here.
public struct DesktopPageLeaves: Equatable, Sendable {
    public enum What: Equatable, Sendable {
        /// `commandW`: by Ctrl+W; else its row's ✕ or, `fromItsMenu`, its menu.
        case tab(UUID, commandW: Bool, fromItsMenu: Bool = false)
        /// Archive Tab in its menu, or Remove Pin.
        case archive(UUID)
        case peek(UUID)
        /// A group with every tab in it (MainWindowController.closeGroupAsking); `closing`: Close, whose tabs Ctrl+Shift+T brings back
        /// together, else Delete.
        case group(UUID, closing: Bool)
        /// Back on a tab a link opened, whose first page it is: it closes to `to` (BackToReferrer).
        case back(UUID, to: UUID)
    }

    public enum Answer: Equatable, Sendable {
        /// Every page let go: it closes, in this window.
        case closes(What, window: UUID)
        case stays(What, window: UUID)
    }

    private struct Leave: Equatable, Sendable {
        var what: What
        var window: UUID
        var pages: Set<UUID>
    }

    private var leaves: [Leave] = []

    public init() {}

    public var isEmpty: Bool { leaves.isEmpty }

    /// Asks `pages` for `what`. Again while they are asked starts over: a window that went took its answers with it.
    public mutating func ask(_ what: What, pages: [UUID], window: UUID) {
        leaves.removeAll { $0.what == what || !$0.pages.isDisjoint(with: pages) }
        if !pages.isEmpty { leaves.append(Leave(what: what, window: window, pages: Set(pages))) }
    }

    /// The page `id` lets go, or was told to stay. Nil: nobody asked, or others have yet to answer.
    public mutating func answered(_ id: UUID, leaves goes: Bool) -> Answer? {
        guard let at = leaves.firstIndex(where: { $0.pages.contains(id) }) else { return nil }
        let leave = leaves[at]
        guard goes else {
            leaves.remove(at: at)
            return .stays(leave.what, window: leave.window)
        }
        leaves[at].pages.remove(id)
        guard leaves[at].pages.isEmpty else { return nil }
        leaves.remove(at: at)
        return .closes(leave.what, window: leave.window)
    }
}
