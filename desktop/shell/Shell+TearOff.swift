import CraCore
import Foundation

extension Shared {
    /// AppDelegate.tearOffTab: a tab let go outside every window opens in a Blank Window where it was let go, the size of the
    /// one it came from. Nothing takes a drag that Esc ended either, and a page can't tell the two apart.
    func tearOff(_ id: UUID, at point: CGPoint, from source: Shell) -> Bool {
        let over = windows.values.contains { $0.frame?.contains(point) == true }
        guard TabTearOff.tearsOff(isTab: store.item(id)?.isTab == true, incognito: store.isIncognito(item: id), dropAccepted: false, overAppWindow: over) else { return true }
        let size = source.frame?.size ?? CGSize(width: 1200, height: 800)
        // Another screen's room isn't known here: the window stays under the pointer, and the system keeps it in reach.
        let room = source.screen.flatMap { $0.contains(point) ? $0 : nil } ?? CGRect(origin: point, size: .zero).insetBy(dx: -size.width, dy: -size.height)
        let session = store.addBlankWindow(frame: NSStringFromRect(TabTearOff.frame(size: size, droppedAt: point, visible: room)))
        if TabTearOff.copiesTab(pinned: store.isPinned(id)) { store.copyToBlankWindow(id, window: session.id) } else { store.moveToBlankWindow(id, window: session.id) }
        open(session.id, from: source)
        return true
    }
}
