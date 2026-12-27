import CraCore
import Foundation

/// What the sidebar's menus do (SidebarMenus.swift), by the interface's names for them.
extension Shell {
    /// Says how many tabs went, once someone does something here.
    func tellArchived() {
        if let text = shared.archived.take(userPresent: true, toastOn: store.settings.autoArchiveToast) { toast(text) }
    }

    func act(_ name: String, on id: UUID, to target: UUID?) -> Bool {
        if let space = store.space(id) {
            if let press = DesktopSpaceMenu.Press(name) { return act(press, on: space, to: target) }
            return name == "moveTo" ? target.map { moveBlankWindow(asking: $0) } ?? false : act(name, onSpace: space)
        }
        guard let item = store.item(id) else { return false }
        let tab = item.tab
        switch name {
        case "rename": rename(tab: id)
        case "usePageTitle": store.rename(id, to: nil)
        case "duplicate": if item.isFolder { store.duplicateGroup(id, window: nil, copyIcon: { _, _ in }) } else if item.isSplit { store.duplicateSplit(id, window: nil) } else { store.duplicateTab(id) }
        case "moveToSpace":
            guard let target, store.space(target) != nil else { return false }
            return moving([id], toSpace: target) { [weak self] in
                guard let self else { return false }
                store.moveTab(id, toSpace: target, window: window)
                return true
            }
        case "newFolderInside" where item.isFolder:
            let folder = store.createFolder(named: L10n.tr("New Folder"), in: id, index: 0)
            store.setExpanded(id, true)
            renaming = folder.id
        case "folderAuto" where item.isFolder: store.setFolderIcon(nil, for: id)
        case "folderWhite" where item.isFolder: store.setFolderIcon(.white, for: id)
        case "folderBlack" where item.isFolder: store.setFolderIcon(.black, for: id)
        case "deleteFolder" where item.isFolder: store.deleteFolder(id)
        case "shareLink":
            guard let tab, let item = store.item(id) else { return false }
            share(page: tab.url, title: item.displayTitle)
        case "mailLink":
            guard let tab, let item = store.item(id), let mail = PageShare.mail(title: item.displayTitle, url: CleanURL.withoutTrackers(tab.url)) else { return false }
            order("mail", text: mail)
        case "copyLink":
            guard let tab else { return false }
            order("copy", text: CleanURL.withoutTrackers(tab.url))
        case "mute":
            guard let tab else { return false }
            store.setMuted(id, !tab.muted)
            order(tab.muted ? "unmutePage" : "mutePage", id: id)
        case "cast" where tab?.url.hasPrefix("http") == true:
            // Its page is shown, and made if it sleeps: Chrome's dialog is about the page in front.
            if store.selectedTabID != id { store.selectTab(id, window: window) }
            order("cast", id: id)
        case "moveToContainer", "newContainer": return act(container: name, on: id, to: target)
        case "notifyMe" where tab != nil: showNotifyMe(for: id)
        case "reset" where tab != nil: reset(id)
        case "replacePin" where tab != nil: store.setPinnedHomeToCurrent(id)
        case "unload" where tab != nil:
            unload(id)
        case "openInSplit" where tab != nil: return openInSplit(tab: id)
        case "addSplitView":
            // From its row or a split's: beside the page it is.
            guard let pane = item.isSplit ? item.children.first : id else { return false }
            if store.selectedTabID.map({ store.paneTabIDs(for: $0).contains(pane) }) != true { store.selectTab(pane) }
            perform("addSplitView")
        case "separate" where tab != nil: store.separateFromSplit(id)
        case "copyMarkdown":
            guard let tab else { return false }
            order("copy", text: CleanURL.markdown(title: item.displayTitle, url: tab.url))
        case "separateAll" where item.isSplit: store.separateAll(id)
        case "flip" where item.isSplit: store.flipSplitOrientation(id)
        case "resetName" where item.isSplit: store.resetSplitNameAndIcon(id)
        case "archive" where item.isSplit: for pane in item.children { archive(pane) }
        case "close" where item.isSplit: if let pane = item.children.first { close(pane) }
        case "archiveOthers" where item.isSplit: if let pane = item.children.first { store.archiveOtherTabs(pane) }
        case "archiveBelow" where item.isSplit: if let pane = item.children.first { store.archiveTabsBelow(pane) }
        // Arc's Archive Tab, and Remove Pin on a pinned tab, which archives it too.
        case "archive" where tab != nil: archive(id)
        case "archiveOthers" where tab != nil: store.archiveOtherTabs(id)
        case "archiveBelow" where tab != nil: store.archiveTabsBelow(id)
        case "archiveAbove" where tab != nil: store.archiveTabsAbove(id)
        case "archiveAbove" where item.isSplit: if let pane = item.children.first { store.archiveTabsAbove(pane) }
        case "share" where item.isSplit: share(FolderShareLink.url(for: FolderShareLink.picked(item.children.compactMap(store.item))), kind: L10n.tr("Split View"), copied: L10n.tr("Folder"))
        default: return act(more: name, on: item, to: target)
        }
        return true
    }

    private func act(_ name: String, onSpace space: Space) -> Bool {
        // Behind a lock only its name changes, and deleting it asks who it is first.
        guard !store.isLocked(space: space.id) || ["rename", "delete"].contains(name) else { return false }
        switch name {
        case "rename": renaming = space.id
        case "newFolder": renaming = store.newFolder(inSpace: space.id)?.id
        case "clearToday": store.clearToday(space.id, playing: audible)
        case "tidy": return tidy(space.id)
        case "closeFavoritesCard": store.dismissFavoritesEmptyState(space.favoritesContainerID)
        case "togglePinned": store.togglePinnedCollapsed(space.id)
        case "delete":
            guard store.orderedSpaces.count > 1 else { return false }
            delete(space: space)
        default: return false
        }
        return true
    }
}

extension Shared {
    /// AppComposition's archive pass: at the start, then every 30 minutes.
    func archivePasses() {
        archived.archived(store.runAutoArchive(), toastOn: store.settings.autoArchiveToast)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1800))
            self?.archivePasses()
        }
    }
}
