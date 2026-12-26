import CraCore
import Foundation

/// What a row's menu needs besides the row: told once, for every space.
struct GroupsState: Encodable {
    /// Dia's 8, as the light and the dark menu draw them, then the user's last own ones.
    var swatches: [Swatch]
    var recents: [Swatch]
    /// Settings ▸ Tab colors: a tab takes one too.
    var tabs: Bool?
    struct Swatch: Encodable {
        var id: String
        var css: String
    }
}

/// A group's colour, or a tab's: `own` when it isn't one it is in that gives it.
struct TintState: Encodable {
    var id: String
    var own: Bool?
    /// The box round a group, and its name; the swatch behind a tab. Display P3, for the space as it is.
    var box: String
    var title: String?
}

extension Shell {
    /// SpaceListView.applyDrop and performDrop: the row let go in a list or a folder, with the others picked. `copying`: Alt was held.
    func drop(_ id: UUID, in list: UUID, at index: Int?, copying: Bool) -> Bool {
        guard let into = store.item(list) else { return false }
        let group = group(for: id), own = store.spaceID(ofItem: id), folder = into.isFolder && !into.isLiveFolder && index == 0
        guard !group.contains(where: { $0 == list || store.folderChain(of: list).contains($0) }) else { return false }
        if copying, SidebarOptionDrop.copies(allowsCopy: true, allowsMove: false, draggedIsTab: store.item(id)?.isTab == true, picked: group.count, place: folder ? .folder : .slot) {
            var made: SidebarItem?
            store.withPinningWindow(window) { made = store.copyTab(id, to: list, index: index ?? into.children.count, window: window) }
            return made != nil
        }
        return moving(group, toSpace: store.spaceID(ofItem: list)) { [weak self] in
            self?.settle(group, in: list, at: index ?? into.children.count, folder: folder, from: own)
            return self != nil
        }
    }

    private func settle(_ group: [UUID], in list: UUID, at index: Int, folder: Bool, from own: UUID?) {
        store.withPinningWindow(window) {
            if folder, !store.isExpanded(list) { store.dropIntoFolder(group, folder: list) } else { store.moveItems(group, to: list, index: index) }
        }
        // From another window: the page comes along.
        if own != store.focusedSpaceID { for tab in group where store.item(tab)?.isTab == true { store.tookTab(tab, into: window) } }
    }

    /// The dragged tab let go on a row's middle: with the others picked, together or not at all (SplitDropPicks).
    func combine(_ id: UUID, onto: UUID, leading: Bool) -> Bool {
        let group = group(for: id)
        guard let target = store.item(onto), !group.contains(onto), group.allSatisfy({ store.item($0)?.isTab == true }) else { return false }
        return moving(group, toSpace: store.spaceID(ofItem: onto)) { [weak self] in self?.combine(id, group: group, onto: target, leading: leading) ?? false }
    }

    private func combine(_ id: UUID, group: [UUID], onto target: SidebarItem, leading: Bool) -> Bool {
        let onto = target.id
        if target.isSplit {
            guard SplitDropPicks.fit(group.count, into: target.children.count, limit: store.splitPaneLimit) else { return false }
            for tab in group { store.addToSplit(onto, tabID: tab, at: nil) }
        } else {
            guard target.isTab, SplitDropPicks.fit(group.count, into: 1, limit: store.splitPaneLimit),
                  let made = store.combineIntoSplit(id, picks: group, onto: onto, leading: leading) else { return false }
            store.selectTab(store.paneID(for: id, in: made) ?? id)
        }
        clearPicks()
        return true
    }

    /// Text, a link or a file let go in a list (SpaceListView.dropLink): a new tab behind the page. `rows` is what each thing dragged holds.
    func drop(link command: ShellCommand) -> Bool {
        guard let list = command.id, let into = store.item(list), !into.isLiveFolder, !into.isTab, !into.isSplit, store.spaceID(ofItem: list) == store.focusedSpaceID else { return false }
        guard let tab = tab(of: command) else { return false }
        store.createTab(url: tab.url, title: tab.title, in: store.focusedSpaceID, select: false, parent: list, index: command.n ?? into.children.count, window: window, fresh: true)
        return true
    }

    /// What was let go, as a tab.
    func tab(of link: ShellCommand) -> SidebarLinkDrop.Tab? {
        let item = SidebarLinkDrop.Item(url: link.url, name: link.name, text: link.text, file: link.path)
        return SidebarLinkDrop.tab(from: [item], search: { [commandBar] in commandBar.engine.searchURL($0) }, searchName: commandBar.engine.searchEngine.name)
    }

    /// The row let go on another space's icon.
    func drop(_ id: UUID, onSpace space: UUID) -> Bool {
        guard store.space(space) != nil, store.spaceID(ofItem: id) != space else { return false }
        let group = group(for: id)
        return moving(group, toSpace: space) { [weak self] in
            guard let self else { return false }
            store.moveTabs(group, toSpace: space)
            if store.focusedSpaceID != space { clearPicks() }
            return true
        }
    }

    /// Every picked tab when this is one (DesktopMiddleClick).
    private func middleClose(_ id: UUID) {
        let group = store.isFavorite(id) ? [id] : group(for: id)
        closeInOrder(Array(group)) { id in
            switch DesktopMiddleClick.on(kept: store.isPinned(id) || store.isFavorite(id), open: store.selectedTabID == id || hasPage(id)) {
            case .unload: close(id, fromItsMenu: true)
            case .close: close(id)
            case .nothing: break
            }
        }
        hand.picks.picks.subtract(group)
    }

    /// Rows of the menus and clicks past Shell+Menu.swift's (SidebarMenus.swift, SpaceColumnView's tiles).
    func act(more name: String, on item: SidebarItem, to target: UUID?) -> Bool {
        let id = item.id, parts = name.split(separator: ":", maxSplits: 1).map(String.init)
        switch parts[0] {
        case "middleClick" where item.isTab: middleClose(id)
        case "close" where item.isTab: close(id, fromItsMenu: true)
        case "shareEasel":
            guard let easel = item.tab.flatMap({ Easel.id(fromURL: $0.url) }) else { return false }
            share(easel: easel)
        case "newSpaceWith" where !item.isLiveFolder: newSpace(with: [id])
        case "editPinned": return editPinnedURL(id)
        case "separateFavorite": return separateFavorite(id)
        case "removeFavorite" where store.isFavorite(id): store.removeFavorite(id)
        case "separatePinned": return separatePinned(id)
        case "backToPinned" where item.tab != nil:
            store.selectTab(id)
            reset(id)
            peeks.drop(from: id)
        case "moveToFolder":
            guard item.isTab, let target, store.item(target)?.isFolder == true else { return false }
            return moving([store.splitContaining(id)?.id ?? id], toSpace: store.spaceID(ofItem: target)) { [weak self] in
                guard let self else { return false }
                guard store.settings.folderCards else { return store.moveTabToFolder(id, folder: target, window: window) }
                store.moveTabToGroup(id, group: target)
                return true
            }
        case "newFolderWith" where item.isTab:
            store.withPinningWindow(window) { renaming = store.createFolder(with: [store.splitContaining(id)?.id ?? id]).id }
        case "newHeader": return newHeader(with: [id])
        case "newGroupWith":
            guard item.isTab, let group = store.newGroup(with: id) else { return false }
            renaming = group
        case "colour" where parts.count == 2: return paint(item, parts[1])
        // A favorite's Tile Color ▸ (SpaceColumnView's menu).
        case "tile" where store.isFavorite(id):
            let hex = parts.count == 2 ? parts[1] : nil
            guard hex.map({ HexColor.components($0) != nil }) ?? true else { return false }
            store.setTileColor(hex, for: [id])
        // A favorite's Show Unread Badge, for its site.
        case "unreadBadge":
            guard badges(item) != nil, let host = item.tab.flatMap({ FavoriteBadge.host(of: $0.url) }) else { return false }
            store.settings.toggleFavoriteBadge(host: host)
        case "calendar" where parts.count == 2: return act(calendar: parts[1], item)
        case "tileForAll" where store.isFavorite(id):
            guard let space = store.space(store.focusedSpaceID) else { return false }
            store.setTileColor(item.tab?.tileColor, for: store.favoriteTabs(in: space).map(\.id))
        case "undoNew" where item.isFolder: return undoesFromNameField(id, typed: item.title ?? "")
        case "noColour" where item.isTab: store.setTabColor(nil, for: id)
        case "noColour" where item.isFolder: store.setGroupColor(nil, for: id)
        default: return item.isFolder ? act(onGroup: name, item) : false
        }
        return true
    }

    /// A group's own rows (SidebarMenus.addGroupRows).
    private func act(onGroup name: String, _ group: SidebarItem) -> Bool {
        let id = group.id, cards = store.settings.folderCards, pinned = store.isPinned(id)
        switch name {
        case "share": share(FolderShareLink.url(for: FolderShareLink.folder(group) { store.children(of: $0) }), kind: TabGroupEdits.containerName(cards: cards))
        case "pinGroup": if pinned { store.unpinGroup(id) } else { store.pinGroup(id) }
        case "openAll":
            guard !PinnedTabOpening.folderTabs(id, item: { store.item($0) }).isEmpty else { return false }
            store.openPinnedFolderInToday(id, window: window)
        case "newTabInGroup": openBar(.newTab, group: id)
        case "newGroupInside":
            guard let made = store.newGroup(inside: id) else { return false }
            renaming = made
        case "separateTabs": store.separateTabs(id)
        case "copyAllLinks":
            let urls = store.tabs(under: id).compactMap { $0.tab?.url }
            guard !urls.isEmpty else { return false }
            copyLinks(urls)
        case "removeGroup": store.deleteFolder(id, closing: TabGroupEdits.closesWhole(belowLine: !pinned, cards: cards))
        case "createFolder" where group.isTabGroup:
            guard let folder = store.folderFromGroup(id) else { return false }
            store.setExpanded(folder.id, true)
        case "removeHeader": store.removeGroupHeader(id)
        // Its ✕ (SpaceListView.closeTabGroup), and Arc's − on a closed folder (closeTabsInSight).
        case "closeTabs":
            guard group.isLinkGroup || group.isTabGroup || cards && !pinned else { return false }
            if cards, !group.isLinkGroup { store.deleteFolder(id, closing: true) } else {
                store.keepClosedGroup(id)
                closeInOrder(store.tabs(under: id).map(\.id)) { self.close($0) }
            }
        case "closeInSight":
            let inside = store.tabs(under: id).map(\.id)
            let shown = FolderPeek.shown(peeked: store.peekedTabs(in: id, window: window).map(\.id), showsLoaded: store.settings.showLoadedTabsInClosedFolders, isLoaded: store.hasPage) { inside }
            closeInOrder(FolderPeek.closedByMinus(inSight: shown, isLoaded: store.hasPage, tabsInside: inside)) { self.close($0) }
        default: return false
        }
        return true
    }

    /// A swatch: again on its own colour takes it off (GroupColor.clicked).
    private func paint(_ item: SidebarItem, _ name: String) -> Bool {
        guard let colour = GroupColor(rawValue: name) else { return false }
        if item.isTab {
            guard store.settings.tabColors else { return false }
            store.setTabColor(GroupColor.clicked(colour, own: item.tabColor), for: item.id)
        } else {
            guard item.isFolder, store.settings.folderCards else { return false }
            store.pickGroupColor(GroupColor.clicked(colour, own: item.groupColor), for: item.id)
        }
        return true
    }

    /// MainWindowController.separatePinnedTab: the page it is on in a new tab of Today, and it goes back to its own, open.
    private func separatePinned(_ id: UUID) -> Bool {
        guard let tab = store.item(id)?.tab, store.isPinned(id), tab.liveItemURL == nil, tab.url != tab.savedURL else { return false }
        _ = store.createTab(url: tab.url, title: tab.savedTitle, in: store.spaceID(ofItem: id), select: false, index: 0, window: window)
        reset(id)
        store.selectTab(id)
        return true
    }

    /// MainWindowController.separateFavorite: its page in a new tab of Today, and it stays, open.
    private func separateFavorite(_ id: UUID) -> Bool {
        guard let tab = store.item(id)?.tab, store.isFavorite(id) else { return false }
        clearPicks(anchor: id)
        let page = store.createTab(url: tab.url, title: tab.savedTitle, in: store.focusedSpaceID, select: false, index: 0, window: window)
        store.markDuplicateRead(page.id)
        if tab.url != tab.savedURL { reset(id) }
        store.selectTab(id)
        return true
    }

    /// MainWindowController.editPinnedURL: a page on the old one goes to the new.
    private func editPinnedURL(_ id: UUID) -> Bool {
        guard let tab = store.item(id)?.tab, store.isPinned(id), tab.liveItemURL == nil else { return false }
        return ask(.pinnedURL(tab.savedURL)) { [weak self] n, typed in
            guard n == 0, let self, let url = TypedURL.pinnedDestination(typed), let before = self.store.item(id)?.tab,
                  self.store.setPinnedURL(id, to: url), before.url == before.savedURL, before.url != url else { return }
            self.order("navigate", id: id, text: url)
        }
    }

    /// AppDelegate.undoClosedTab: the last group made, tidying, empty space deleted or favorite taken off, else the tab closed last. The page has it
    /// first, and keeps it where there is text (CraView::OnKey).
    func undoes(_ press: DesktopKeys.Press, phase: KeyPhase) -> Bool {
        guard phase == .afterPage || phase == .interface, press == DesktopKeys.Press(key: "z", ctrl: true),
              little == nil, !isOnboarding, asking == nil else { return false }
        if undoesInEasel() { return true }
        if undoNewGroup() || store.undoTidy() || undoDeleteSpace() || !incognito && store.undoRemoveFavorite(in: window, peek: closedPeek) { return true }
        store.recordCommandUse("reopenClosedTab")
        return reopenClosed(undo: true)
    }

    private func undoDeleteSpace() -> Bool { !store.isStandalone(window: window) && store.undoDeleteSpace(in: window, peek: closedPeek) }

    private func undoNewGroup() -> Bool {
        let group = store.groupToUndo
        guard store.undoNewGroup(peek: closedPeek) else { return false }
        if renaming == group { renaming = nil }
        return true
    }

    /// Ctrl+Z in the name field New Group opens, before a name is typed there.
    private func undoesFromNameField(_ id: UUID, typed: String) -> Bool {
        let group = store.groupToUndo
        return TabGroupEdits.undoesFromNameField(renaming: renaming, typed: typed, made: group, name: group.flatMap { store.item($0)?.title }) && id == group && undoNewGroup()
    }

    /// New Folder, a group on cards: the rows picked go in it, as in Arc (#2516), else it is empty.
    func newFolder(in space: UUID) {
        let rows = newGroupTargets(open: nil)
        if store.settings.folderCards {
            if rows.isEmpty { renaming = store.newGroup(inSpace: space) } else { group(rows) }
            return
        }
        guard let folder = store.newFolder(inSpace: space)?.id else { return }
        if !rows.isEmpty {
            store.withPinningWindow(window) { store.moveItems(rows, to: folder, index: nil) }
            clearPicks()
        }
        renaming = folder
    }

    /// New Group with Tab, a command with no key of its own: the rows picked, in the sidebar's order, else the open tab.
    func newGroupWithTab() { group(newGroupTargets(open: store.selectedTabID)) }

    private func group(_ tabs: [UUID]) {
        guard let first = tabs.first, let group = tabs.count == 1 ? store.newGroup(with: first) : store.newGroup(with: tabs) else { return }
        clearPicks()
        renaming = group
    }

    private func newGroupTargets(open: UUID?) -> [UUID] {
        let space = store.focusedSpaceID
        return TabGroupEdits.targetsForNewGroup(picked: picks.filter { store.spaceID(ofItem: $0) == space }, order: store.pickableRows(in: space, window: window).map(\.id),
                                                folders: store.folderChain(of:), open: open)
    }

    /// What decides between two commands on one key (AppDelegate.sharedShortcutContext).
    var sharedShortcut: SharedShortcut.Context {
        if little != nil || shownPeek != nil { return .init(littleWindowInFront: true) }
        // A field of the interface's has the keys.
        if commandBar.isOpen || renaming != nil { return .init() }
        let tabs = newGroupTargets(open: nil)
        let groups = tabs.first.map { tabs.count == 1 ? store.newGroupPlace(with: $0) != nil : store.newGroupPlace(with: tabs) != nil } ?? false
        return .init(canGroupPickedRows: groups, findOpen: pageTurn.find != nil)
    }

    // MARK: What the interface draws

    var groupsState: GroupsState? {
        let cards = store.settings.folderCards, tabs = store.settings.tabColors
        guard cards || tabs else { return nil }
        let swatch = { (c: GroupColor) in GroupsState.Swatch(id: c.rawValue, css: "light-dark(\(Self.p3(c.swatch(dark: false))), \(Self.p3(c.swatch(dark: true))))") }
        return GroupsState(swatches: GroupColor.dias.map(swatch), recents: store.settings.recentGroupColors.map(swatch), tabs: tabs ? true : nil)
    }

    static func p3(_ c: RGB, _ alpha: Double = 1) -> String {
        let n = { (v: Double) in String(format: "%.3f", v) }
        return "color(display-p3 \(n(c.r)) \(n(c.g)) \(n(c.b))\(alpha == 1 ? "" : " / \(n(alpha))"))"
    }

    func tint(of item: SidebarItem) -> TintState? {
        let own = item.isTab && store.settings.tabColors ? item.tabColor : nil, carded = item.isFolder && store.settings.folderCards
        guard own != nil || carded else { return nil }
        let space = store.spaceID(ofItem: item.id).flatMap(store.space) ?? store.focusedSpace
        let under = DesktopPalette.under(theme: space.theme, pageColor: pageTint(of: space.id), systemDark: systemDark, forcedDark: forcedDark,
                                         translucent: store.settings.translucentSidebar, along: gradientStretch)
        if let own { return TintState(id: own.rawValue, own: true, box: Self.p3(own.swatch(dark: under.dark))) }
        let drawn = GroupColor.drawn(item.id, cards: true, item: { store.item($0) }), tones = drawn.tones(dark: under.dark)
        return TintState(id: drawn.rawValue, own: item.groupColor == drawn ? true : nil, box: Self.p3(tones.box, tones.boxAlpha), title: under.title(of: drawn).map { Self.p3($0) })
    }

    /// The part of the window's gradient under its sidebar (SpaceListView.gradientStretch): over the page it has a whole one of its own.
    private var gradientStretch: ClosedRange<Double> {
        guard let size = (store.window(window).fullScreen ? screen : frame)?.size else { return 0...1 }
        return SpaceGradient.stretch(sidebar: sidebarWidth, right: store.settings.sidebarSide == .right, floating: !sidebarVisible, width: size.width, height: size.height)
    }

    /// The rows of its menu that can't act (SidebarMenus' `enabled`).
    func dimmed(_ item: SidebarItem) -> [String]? {
        guard item.isFolder, !item.isLiveFolder else { return nil }
        var off: [String] = []
        if store.isPinned(item.id), PinnedTabOpening.folderTabs(item.id, item: { store.item($0) }).isEmpty { off.append("openAll") }
        guard store.settings.folderCards else { return off.isEmpty ? nil : off }
        if store.isPinned(item.id) ? !TabGroupEdits.canUnpin(item.id, item: { store.item($0) }) : store.isBlank(space: store.spaceID(ofItem: item.id)) { off.append("pinGroup") }
        if store.newGroupPlace(inside: item.id) == nil { off.append("newGroupInside") }
        return off.isEmpty ? nil : off
    }

    /// Move to Folder ▸, and on cards Move to Group ▸, whose Today groups are in it too.
    func places(in space: Space) -> [SpaceMenuState.Place] {
        guard store.settings.folderCards else {
            return FolderMoveTarget.menu(in: space, children: { store.children(of: $0) }).map { .init(id: $0.folderID, title: $0.name, depth: $0.depth) }
        }
        return TabGroupEdits.moveTargets(in: [space.pinnedContainerID, space.todayContainerID], item: { store.item($0) }).compactMap(store.item).map {
            .init(id: $0.id, title: $0.title ?? ($0.isTabGroup ? L10n.tr("Untitled") : L10n.tr("Folder")), depth: 0)
        }
    }
}
