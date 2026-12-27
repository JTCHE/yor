import CraCore
import Foundation

/// Where the tabs a page opens go (BrowserManager's of the same names).
extension Shell {
    /// A page the engine made (a link's new tab, window.open): its tab, where the Mac puts it from `opener`'s.
    func adoptPage(url: String, opener: UUID?, select: Bool) -> UUID {
        // A script's window from a Little Window is another one, which takes the page once it is there.
        if little != nil {
            let page = PeekPage(id: UUID(), url: url, profile: littlePage?.profile)
            littleLeaving.append(page)
            shared.openLittle(url, space: little?.target.picked, page: page.id, from: self, tab: littlePage?.id)
            return page.id
        }
        // A pinned tab's sign-in window peeks (browserManagerPeekPopupHost).
        let peeksPopup = pageTurn.peeksPopup
        pageTurn.peeksPopup = nil
        if select, let opener, opener == peeksPopup, store.item(opener) != nil { return openPeek(url, from: opener) }
        // A link in a Peek leaves it, for a tab below the one the Peek waits on (PeekTrigger.leavesPeek).
        // A page an agent works in out of sight, or beside the person's, opens nothing in front of them (MCPServer.keepsPagesTabBehind).
        let select = select && opener.map { MCPServer.shared.keepsPagesTabBehind($0, onScreen: agents.visibleTabIDs.contains($0)) } != true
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
            openedBehind(tab)
            DesktopExtensionTabs.shared.openedInBackground(tab)
        }
        shared.holders[tab] = window
        if let opener { shared.agentOpeners[tab] = opener }
        return tab
    }

    private func openedBehind(_ tab: UUID) {
        store.markUnread(tab, true)
        let at = store.spaceID(ofItem: tab)
        if let text = BackgroundTabToast.text(sidebarVisible: sidebarVisible, tabSpace: at, shownSpace: store.focusedSpaceID, tabSpaceTitle: at.flatMap { store.space($0)?.title }) {
            toast(text, shows: tab)
        }
    }

    /// openLinkTab(inBackground:inGroup:): a link's tab at `slot` in `source`'s group, loaded behind the page.
    func openBehind(_ url: String, from source: UUID, in slot: LinkTabPlacement.Slot) {
        let space = store.spaceID(ofItem: source) ?? store.focusedSpaceID
        if !isStandalone(space), let existing = store.reusableTab(for: url, in: space, referrer: source, window: window) { return store.selectTab(existing, in: space, window: window) }
        let tab = store.createTab(url: url, in: space, select: false, parent: slot.parent, index: slot.index, window: window, referrer: source).id
        openedBehind(tab)
        order("load", id: tab)
    }

    /// Pop-ups Chromium held back on `page`, as tabs of its (BrowserManager.openBlockedPopups): the one `n`, or all.
    func openPopups(_ n: Int?, of page: UUID) {
        let source = peeks[page]?.source ?? page
        guard store.item(source) != nil, let picked = shared.popups[page]?.open(n), !picked.isEmpty else { return }
        let space = store.spaceID(ofItem: source) ?? store.focusedSpaceID
        for o in BlockedPopups.openings(picked, backgroundTabsBelowCurrent: store.settings.backgroundTabsBelowCurrent,
                                        pageHasSlot: store.linkTabSlot(below: source, afterEarlierLinks: false, space: space) != nil,
                                        pinnedPage: store.isPinned(source), newTabsAtTop: store.settings.newTabsAtTop, routedSpace: { _ in nil }) {
            let slot = linkSlot(from: source, space: space, trying: LinkTabPlacement.popupSlots(
                background: true, backgroundTabsBelowCurrent: o.afterEarlierLinks, standalone: isStandalone(space),
                pinnedFolderLinks: store.settings.linksStayInPinnedFolders)).slot
            let tab = store.createTab(url: o.popup.url, in: space, select: o.shown, parent: slot?.parent, index: slot?.index, window: window, referrer: source).id
            if !o.shown {
                openedBehind(tab)
                order("load", id: tab)
            }
        }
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
