import CraCore
import Foundation

/// The keyboard on the sidebar's rows (SidebarKeyRing), as MainWindowController+KeyRing runs it.
extension Shell {
    var ringState: String? {
        switch keyRing {
        case nil: nil
        case .newTab: "newTab"
        case .item(let id): id.uuidString
        }
    }

    /// The rows as the sidebar draws them.
    var ringStops: [SidebarKeyRing.Stop] {
        let space = store.focusedSpace
        guard !store.isLocked(space: space.id) else { return [] }
        func rows(_ list: UUID) -> [SidebarKeyRing.Stop] {
            store.children(of: list).flatMap { [.item($0.id)] + ($0.isFolder && store.isExpanded($0.id) ? rows($0.id) : []) }
        }
        return SidebarKeyRing.stops(favorites: store.children(of: store.shownFavoritesID(of: space)).map(\.id),
                                    rows: rows(space.pinnedContainerID) + [.newTab] + rows(space.todayContainerID))
    }

    /// `key`: the browser's name for it.
    func ringKey(_ key: String) {
        guard keyRing != nil else { return }
        let codes: [String: UInt16] = ["ArrowDown": 125, "ArrowUp": 126, "Enter": 36, "Escape": 53]
        let pressed = SidebarKeyRing.key(keyCode: codes[key] ?? .max, characters: key.count == 1 ? key : nil, command: false, control: false)
        switch SidebarKeyRing.outcome(of: pressed, at: keyRing, in: ringStops) {
        case .ring(let stop): keyRing = stop
        case .choose(let stop): choose(stop)
        case .end, .pass: keyRing = nil
        case .type(let text):
            keyRing = nil
            openBar(.newTab)
            commandBar.setQuery(text)
        case .keep: break
        }
    }

    /// A folder opens or closes and keeps the ring.
    private func choose(_ stop: SidebarKeyRing.Stop) {
        guard case .item(let id) = stop else {
            keyRing = nil
            return openBar(.newTab)
        }
        guard let item = store.item(id) else { return keyRing = nil }
        if item.isFolder { return store.setExpanded(id, !store.isExpanded(id)) }
        keyRing = nil
        let tab = item.isSplit ? item.split?.focusTabID.flatMap { item.children.contains($0) ? $0 : nil } ?? store.children(of: id).first(where: \.isTab)?.id : id
        if let tab, !store.openDraggedOutFavorite(tab, window: window) { store.selectTab(tab) }
    }
}
