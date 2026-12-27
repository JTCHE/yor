import CraCore
import Foundation

/// ProfileMoveDialog: every move of tabs to a space that a person makes goes through here. One on another profile is asked
/// about first (CraCore's ProfileMove), for the pages load anew there.
extension Shell {
    static let skipsProfileMoveKey = "shouldBypassConfirmInterProfileMoveDialog"

    /// Runs `move` at once when `ids` keep their profile in the space `sid`, else once the person agrees. Cancel leaves everything
    /// as it was, "Don’t ask again" too. True: moved, or asked.
    @discardableResult
    func moving(_ ids: [UUID], toSpace sid: UUID?, _ move: @escaping @MainActor () -> Bool) -> Bool {
        guard let sid, let question = store.profileMove(ids, toSpace: sid), !UserDefaults.standard.bool(forKey: Self.skipsProfileMoveKey) else { return move() }
        return ask(.profileMove(question)) { [weak self] n, _ in
            guard n == 0 else { return }
            if self?.dialogSuppressed == true { UserDefaults.standard.set(true, forKey: Self.skipsProfileMoveKey) }
            _ = move()
        }
    }

    /// The open tab, with its split, moves to that space and the window goes along (MainWindowController.moveOpenTab).
    /// `moved`: runs once it moved, not when the question before it is cancelled.
    func moveOpenTab(toSpace sid: UUID, moved: @escaping @MainActor () -> Void = {}) {
        guard let tab = store.selectedTabID else { return }
        moving([store.splitContaining(tab)?.id ?? tab], toSpace: sid) { [weak self] in
            guard let self, store.moveTabAndFollow(tab, toSpace: sid, window: window) else { return false }
            moved()
            return true
        }
    }

    /// The open tab goes into a folder, of another space too; the toast says which.
    func moveOpenTab(toFolder folder: UUID, moved: @escaping @MainActor () -> Void = {}) {
        guard let tab = store.selectedTabID else { return }
        moving([store.splitContaining(tab)?.id ?? tab], toSpace: store.spaceID(ofItem: folder)) { [weak self] in
            guard let self, store.moveTabToFolder(tab, folder: folder, window: window) else { return false }
            toast(PinTabToast.text(folderTitle: store.item(folder)?.title ?? ""))
            moved()
            return true
        }
    }
}
