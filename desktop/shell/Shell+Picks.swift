import CraCore
import Foundation

/// The rows picked with Ctrl- and Shift-click (SidebarUIState's picks on the Mac), as the interface draws them.
struct PicksState: Encodable {
    var ids: [UUID]
    /// Their menu, by the list of the row clicked: Archive Tabs Below is Today's alone (PickedTabsMenu).
    var today: [[MenuRow]]
    var pinned: [[MenuRow]]
    /// And of each pick a closed folder keeps in sight, by its id: it isn't one of the rows the others' menu acts on.
    var tucked: [String: [[MenuRow]]]?
}

/// What the hand is doing in the sidebar.
@MainActor struct SidebarHand {
    var picks = SidebarRowPicks.State()
    /// The open tab at the last pick (PicksAfterOpen), and the space the picks are in.
    var openWhenPicked: UUID?
    var space: UUID?
    /// New Space… from a row's menu: the rows that go into the space once it is made.
    var forNewSpace: [UUID] = []
    /// What a drag that rests in the sidebar opened (Shell+Spring.swift).
    var spring = SidebarSpring()
    /// The covers of the player's open cards (Shell+Island.swift), and whether they are read again in a moment.
    let covers = CompactPlayerArtwork()
    var readsCovers = false
}

extension Shell {
    var picks: Set<UUID> { hand.picks.picks }

    /// The rows an action on this row takes (SidebarUIState.group).
    func group(for id: UUID) -> [UUID] {
        guard picks.count > 1, picks.contains(id) else { return [id] }
        return SidebarRowPicks.acted(on: id, picks: picks, order: pickOrder(around: id), folders: store.folderChain(of:))
    }

    private func pickOrder(around id: UUID) -> [UUID] {
        store.pickableRows(in: store.spaceID(ofItem: id) ?? store.focusedSpaceID, window: window).map(\.id)
    }

    func clearPicks(anchor: UUID? = nil) {
        if !picks.isEmpty || hand.picks.anchor != anchor { hand.picks = .init(anchor: anchor) }
    }

    /// Another tab opened, another space came or a row went: the picks end, or lose it.
    func settlePicks() {
        if let ringed = switcherRing, !TabSwitcherRing.stays(on: ringed, isTab: true, selected: store.selectedTabID) { switcherRing = nil }
        guard !picks.isEmpty else { return }
        let gone = picks.filter { store.item($0) == nil }
        if !gone.isEmpty { hand.picks.picks.subtract(gone) }
        if hand.space != store.focusedSpaceID || !PicksAfterOpen.stay(picks: picks, open: store.selectedTabID, openWhenPicked: hand.openWhenPicked) {
            clearPicks(anchor: store.selectedTabID)
        }
    }

    var picksState: PicksState? {
        guard let any = picks.first else { return nil }
        let all = picks.sorted { $0.uuidString < $1.uuidString }
        guard picks.count > 1 else { return PicksState(ids: all, today: [], pinned: []) }
        let order = pickOrder(around: any), ids = group(for: order.first(where: picks.contains) ?? any)
        let tucked = all.filter { group(for: $0) != ids }.map { ($0.uuidString, menu(ofPicked: group(for: $0), inToday: !store.isPinned($0))) }
        return PicksState(ids: all, today: menu(ofPicked: ids, inToday: true), pinned: menu(ofPicked: ids, inToday: false),
                          tucked: tucked.isEmpty ? nil : Dictionary(uniqueKeysWithValues: tucked))
    }

    private func facts(ofPicked ids: [UUID], inToday: Bool) -> PickedTabsMenu.Picks {
        let tabs = ids.compactMap { id in store.item(id)?.tab.map { (id, $0) } }
        return .init(count: ids.count, anyEasel: tabs.contains { Easel.id(fromURL: $0.1.url) != nil }, clickedInToday: inToday,
                     allMuted: !tabs.isEmpty && tabs.allSatisfy { $0.1.muted }, anySound: tabs.contains { $0.1.muted || audible.contains($0.0) },
                     anyInSplit: ids.contains { store.splitContaining($0) != nil }, paneLimit: store.splitPaneLimit, cards: store.settings.folderCards,
                     anyFolder: ids.contains { store.item($0)?.isFolder == true })
    }

    /// SidebarMenus.picked. "moveTo" is the interface's: it has the spaces.
    private func menu(ofPicked ids: [UUID], inToday: Bool) -> [[MenuRow]] {
        let facts = facts(ofPicked: ids, inToday: inToday)
        return PickedTabsMenu.shown(for: facts).map { $0.flatMap { row -> [MenuRow] in
            let on = switch row {
            case "copyLinks": !links(of: ids).isEmpty
            case "share": link(toPicked: ids) != nil
            case "newFolder": !facts.cards || store.newGroupPlace(with: ids) != nil
            default: PickedTabsMenu.isEnabled(row, for: facts)
            }
            let its = MenuRow(action: row, title: PickedTabsMenu.title(row, for: facts), off: on ? nil : true)
            // On cards a group is what a header is.
            guard row == "newFolder", !facts.cards, store.tabsForNewHeader(ids) != nil else { return [its] }
            return [its, MenuRow(action: Self.newHeader, title: L10n.plural("New Header with %lld Items", one: "New Header with %lld Item", ids.count))]
        } }
    }

    private static let newHeader = "newHeader"

    /// SidebarMenus.newHeaderItem: it asks for a name.
    func newHeader(with ids: [UUID]) -> Bool {
        guard !store.settings.folderCards, store.tabsForNewHeader(ids) != nil else { return false }
        return ask(.newHeader) { [weak self] n, name in
            if n == 0, self?.store.createTabHeader(named: name, with: ids) != nil { self?.clearPicks() }
        }
    }

    /// A picked folder's tabs too (#1972).
    private func links(of ids: [UUID]) -> [String] {
        ids.flatMap { id in store.item(id)?.isFolder == true ? store.tabs(under: id).compactMap(\.tab) : store.item(id)?.tab.map { [$0] } ?? [] }.map(\.url)
    }

    private func link(toPicked ids: [UUID]) -> String? { FolderShareLink.url(for: FolderShareLink.picked(ids.compactMap(store.item)) { store.children(of: $0) }) }

    func run(picks command: ShellCommand) -> Bool {
        guard let name = command.title else { return false }
        if name == "clear" {
            clearPicks()
            return true
        }
        guard let id = command.id, let item = store.item(id), item.isTab || item.isFolder else { return false }
        // `on`: with Shift, the range up to it (SidebarUIState.pick).
        if name == "pick" {
            hand.space = store.focusedSpaceID
            hand.openWhenPicked = store.selectedTabID
            hand.picks = SidebarRowPicks.click(id, range: command.on == true, rows: store.pickableRows(in: store.focusedSpaceID, window: window),
                                               state: hand.picks, open: store.selectedTabID)
            return true
        }
        let ids = group(for: id)
        guard picks.count > 1, picks.contains(id) else { return false }
        let facts = facts(ofPicked: ids, inToday: !store.isPinned(id))
        if name == Self.newHeader {
            return newHeader(with: ids)
        }
        guard PickedTabsMenu.shows(name, for: facts), PickedTabsMenu.isEnabled(name, for: facts) else { return false }
        return act(name, onPicked: ids, facts, to: command.url.flatMap(UUID.init))
    }

    private func act(_ name: String, onPicked ids: [UUID], _ facts: PickedTabsMenu.Picks, to target: UUID?) -> Bool {
        let tabs = ids.filter { store.item($0)?.isTab == true }
        switch name {
        case "copyLinks": copyLinks(links(of: ids))
        case "share": share(link(toPicked: ids))
        case "mute": for id in tabs {
            store.setMuted(id, !facts.allMuted)
            order(facts.allMuted ? "unmutePage" : "mutePage", id: id)
        }
        case "openInSplitView":
            guard let split = store.createSplit(with: ids) else { return false }
            clearPicks()
            store.selectTab(store.paneID(for: ids[0], in: split) ?? ids[0])
        case "duplicate": for id in ids { store.duplicateTab(id) }
        case "moveTo":
            guard let target else {
                newSpace(with: ids)
                return true
            }
            guard store.space(target) != nil, target != store.spaceID(ofItem: ids[0]) else { return false }
            move(ids, toSpace: target)
        case "newFolder" where facts.cards:
            guard let group = store.newGroup(with: ids) else { return false }
            renaming = group
        case "newFolder": store.withPinningWindow(window) { renaming = store.createFolder(with: ids).id }
        case "archive":
            for id in ids where store.item(id)?.isFolder == true { store.deleteFolder(id) }
            closeInOrder(tabs.filter { store.item($0) != nil }) { id in
                if store.isPinned(id) { archive(id) } else { close(id, commandW: facts.cards) }
            }
            clearPicks()
        default: return false
        }
        return true
    }

    /// The open tab goes last, so that closing it doesn't hop through tabs about to close.
    func closeInOrder(_ ids: [UUID], _ close: (UUID) -> Void) {
        let open = store.selectedTabID
        for id in ids.filter({ $0 != open }) + ids.filter({ $0 == open }) { close(id) }
    }

    /// Ctrl+W with tabs picked takes them all (MainWindowController.closeCurrentTab). False with none picked.
    func closePicked() -> Bool {
        let ids = picks.filter { store.item($0)?.isTab == true }
        guard !ids.isEmpty else { return false }
        clearPicks()
        let action = SidebarClose.commandW(anyToday: ids.contains { !store.isPinned($0) }), open = store.selectedTabID
        if action == .archive { store.keepClosedPicks(ids.flatMap { store.isPinned($0) ? store.paneTabIDs(for: $0) : [$0] }, front: open) }
        closeInOrder(Array(ids)) { id in
            if action == .keep || !store.isPinned(id) { close(id, commandW: true) } else { for pane in store.paneTabIDs(for: id) { archive(pane) } }
        }
        return true
    }

    /// The tabs of one Ctrl+W on picks came back: they are picked again.
    func pickReopened() {
        let back = store.takeReopenedPicks()
        guard !back.isEmpty else { return }
        hand.picks = .init(picks: back, anchor: store.selectedTabID)
        (hand.openWhenPicked, hand.space) = (store.selectedTabID, store.focusedSpaceID)
    }

    func copyLinks(_ urls: [String]) {
        order("copy", text: CleanURL.links(urls))
        toast(L10n.tr("Copied item links"))
    }

    /// Asks first, unless told never to again (SidebarMenus.confirmShare).
    func share(_ link: String?, kind: String = L10n.tr("Folder"), copied: String? = nil) {
        guard let link else { return }
        let copy = { [weak self] in
            self?.order("copy", text: link)
            self?.toast(L10n.tr("Copied \(L10n.inline(copied ?? kind)) URL"))
        }
        guard !UserDefaults.standard.bool(forKey: Self.skipsShareWarningKey) else { return copy() }
        ask(.shareLink(kind: kind)) { [weak self] n, _ in
            guard n == 0 else { return }
            if self?.dialogSuppressed == true { UserDefaults.standard.set(true, forKey: Self.skipsShareWarningKey) }
            copy()
        }
    }
    static let skipsShareWarningKey = "skipsShareLinkWarning"

    /// In the order that keeps theirs; the open tab takes the window along.
    func move(_ ids: [UUID], toSpace space: UUID) {
        moving(ids, toSpace: space) { [weak self, store] in
            guard let self else { return false }
            for id in PickedTabsMenu.moveOrder(ids.map { ($0, store.isPinned($0)) }) { store.moveTab(id, toSpace: space, window: window) }
            clearPicks()
            return true
        }
    }

    /// New Space… in Move to ▸: they go into it once it is made (MainWindowController.newSpaceWith).
    func newSpace(with ids: [UUID]) {
        beginSpaceCreation(with: ids)
    }
}
