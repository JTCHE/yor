import CraCore
import Foundation

/// Where the tabs a page opens go (BrowserManager's of the same names).
extension Shell {
    /// A page the engine made (a link's new tab, window.open): its tab, where the Mac puts it from `opener`'s.
    func adoptPage(url: String, opener: UUID?, select: Bool) -> UUID {
        // A script's window from a Little Window is another one, which takes the page once it is there.
        if little != nil {
            let page = PeekPage(id: UUID(), url: url)
            littleLeaving.append(page)
            shared.openLittle(url, space: little?.target.picked, page: page.id, from: self)
            return page.id
        }
        // A link in a Peek leaves it, for a tab below the one the Peek waits on (PeekTrigger.leavesPeek).
        let source = opener.map { peeks[$0]?.source ?? $0 }.flatMap { store.item($0) == nil ? nil : $0 }
        let space = store.focusedSpaceID, standalone = isStandalone(space)
        let (slot, grouped) = source.map {
            linkSlot(from: $0, space: space, trying: LinkTabPlacement.popupSlots(
                background: !select, backgroundTabsBelowCurrent: store.settings.backgroundTabsBelowCurrent, standalone: standalone,
                pinnedFolderLinks: store.settings.linksStayInPinnedFolders))
        } ?? (nil, nil)
        let tab = store.createTab(url: url, select: select, parent: slot?.parent, index: slot?.index, referrer: source).id
        if !select {
            if !standalone, grouped == nil, let source { store.linkOpenedUngrouped(tab, from: source) }
            store.markUnread(tab, true)
            let at = store.spaceID(ofItem: tab)
            if let text = BackgroundTabToast.text(sidebarVisible: sidebarVisible, tabSpace: at, shownSpace: space, tabSpaceTitle: at.flatMap { store.space($0)?.title }) {
                toast(text, shows: tab)
            }
        }
        shared.holders[tab] = window
        return tab
    }

    func isStandalone(_ space: UUID) -> Bool { store.isStandalone(window: window) || store.isStandalone(space: space) }

    func peekExpandSlot(from source: UUID, space: UUID) -> LinkTabPlacement.Slot? {
        linkSlot(from: source, space: space, trying: LinkTabPlacement.peekExpandSlots(
            standalone: isStandalone(space), pinnedFolderLinks: store.settings.linksStayInPinnedFolders)).slot
    }

    /// BrowserManager.firstLinkTabSlot: the first place there is, and that again as `grouped` when a ⌘-click group or a pinned
    /// folder gave it.
    private func linkSlot(from source: UUID, space: UUID, trying kinds: [LinkTabPlacement.PopupSlot])
        -> (slot: LinkTabPlacement.Slot?, grouped: LinkTabPlacement.Slot?) {
        for kind in kinds {
            switch kind {
            case .linkGroup: if let slot = store.linkGroupSlot(for: source) { return (slot, slot) }
            case .pinnedFolder: if let slot = store.pinnedFolderLinkSlot(for: source) { return (slot, slot) }
            case .belowSource(let after): if let slot = store.linkTabSlot(below: source, afterEarlierLinks: after, space: space) { return (slot, nil) }
            case .sourcesTabGroup: if let slot = store.linkTabGroupSlot(for: source) { return (slot, nil) }
            }
        }
        return (nil, nil)
    }
}
