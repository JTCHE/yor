import CraCore
import Foundation

/// A drag that rests on a closed folder, a closed group or a tab opens it (SidebarSpring): the interface times the rest and blinks
/// the row, and this opens it, and closes again what the drag wasn't let go in (SpaceListView.springOpen, springEnded).
extension Shell {
    func run(spring command: ShellCommand) -> Bool {
        switch command.title {
        case "open":
            guard let id = command.id, let item = store.item(id) else { return false }
            if item.isFolder {
                guard !store.isExpanded(id, window: window) else { return false }
                let inSight = store.peekedTabs(in: id, window: window).map(\.id)
                store.setExpanded(id, true, window: window)
                hand.spring.didOpen(id, inSight: inSight)
            } else {
                guard let tab = item.isSplit ? store.focusedPane(of: item) : id else { return false }
                store.selectTab(tab, window: window)
            }
        // `id`: the list, the folder or the tab it was let go in.
        case "end":
            if let place = command.id { hand.spring.dropped(in: store.folderChain(of: place) + [place]) }
            for opened in hand.spring.ended() { store.closeAgain(opened, window: window) }
        default: return false
        }
        return true
    }
}
