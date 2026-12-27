import CraCore
import Foundation

/// What the interface draws of the tab switcher.
struct SwitcherState: Encodable, Equatable {
    struct Card: Encodable, Equatable {
        var id: UUID
        var title: String
        var url: String?
        /// Its own icon, as a row's (ShellState.Row).
        var icon: String?
        var inked: Bool?
        var space: Space?
        /// A split's, in place of its title.
        var panes: [Pane]?
    }
    /// The tab's space, when the switcher spans them all.
    struct Space: Encodable, Equatable { var title: String; var emoji: String; var symbol: String?; var image: String?; var tinted: Bool? }
    /// A pane's picture inside the card's frame (SwitcherSplitLayout).
    struct Pane: Encodable, Equatable { var id: UUID; var url: String?; var icon: String?; var inked: Bool?; var x: Double; var width: Double }
    struct Slide: Encodable, Equatable {
        /// Which one it is, so that each is drawn once.
        var n: Int
        var places: [Int]
        var ms = SwitcherCloseSlide.duration * 1000
        var curve = [SwitcherCloseSlide.curve.x1, SwitcherCloseSlide.curve.y1, SwitcherCloseSlide.curve.x2, SwitcherCloseSlide.curve.y2]
    }
    var cards: [Card]
    var selected: Int
    /// The cards after one that closed come from this many places to the right of their own [SwitcherCloseSlide].
    var slide: Slide?
    var dark: Bool
    /// The focused space's selection colour, as CSS.
    var highlight: String
}

/// Arc's ⌃Tab switcher (UI/TabSwitcher/TabSwitcher.swift): open while the shortcut's modifiers are held.
struct Switcher {
    /// TabSwitcherMetrics: how many cards.
    static let maxItems = 5
    static let thumbnail = CGSize(width: 158, height: 105)

    var tabs: [UUID]
    /// The keys go on from their own card after the pointer (#2320).
    var highlighted: SwitcherHighlight
    var selected: Int { highlighted.card }
    var slide: SwitcherState.Slide?
    var labelsSpaces: Bool
    /// Bits of cra_shell_key's modifiers; letting one go switches.
    var hold: Int
    var shown = false
    /// Every space's tabs are its cards.
    var everywhere = false
    /// Whose pages Close Tab here asked to go: off its cards at once (MainWindowController.closingFromSwitcher).
    var closing: Set<UUID> = []

    mutating func move(_ delta: Int) { highlighted.step(delta, count: tabs.count) }
}

extension Shell {
    static let switcherDeltas = ["recentTab": 1, "recentTabBackward": -1, "recentTabAllSpaces": 1, "recentTabAllSpacesBackward": -1]

    var switcherState: SwitcherState? {
        guard let switcher, switcher.shown, let theme = store.space(store.focusedSpaceID)?.theme.resolved(systemDark: shownDark) else { return nil }
        let dark = theme.isDark
        return SwitcherState(cards: switcher.tabs.compactMap { id in
            store.item(id).map { item in
                let (icon, inked) = Self.ownIcon(item)
                return .init(id: id, title: item.displayTitle, url: item.tab?.url, icon: icon, inked: inked,
                             space: switcher.labelsSpaces ? store.spaceID(ofItem: id).flatMap(store.space).map {
                                 .init(title: $0.title, emoji: $0.emoji, symbol: $0.symbol, image: Self.picture($0.iconImage), tinted: $0.tintsIconImage ? true : nil)
                             } : nil, panes: panes(onCardOf: id))
            }
        }, selected: switcher.selected, slide: switcher.slide, dark: dark, highlight: SwitcherCardFill(accent: theme.accentSource(systemDark: shownDark), dark: dark).css)
    }

    private static func ownIcon(_ item: SidebarItem) -> (String?, Bool?) {
        guard let key = item.tab?.customIconKey, let picture = picture(TabIcons.picture(key)) else { return (nil, nil) }
        return (picture, TabCustomIcon.followsTheme(key: key) ? true : nil)
    }

    private func panes(onCardOf id: UUID) -> [SwitcherState.Pane]? {
        guard let split = store.splitContaining(id) else { return nil }
        let factors = SplitPaneLayout.normalizedFactors(ids: split.children, stored: split.split?.widthFactors ?? [:])
        let frames = SwitcherSplitLayout.paneFrames(in: Switcher.thumbnail, widths: split.children.map { factors[$0] ?? 0 })
        return zip(split.children, frames).compactMap { id, frame in
            store.item(id).map { item in
                let (icon, inked) = Self.ownIcon(item)
                return .init(id: id, url: item.tab?.url, icon: icon, inked: inked, x: frame.minX, width: frame.width)
            }
        }
    }

    /// `held`: the modifiers of the press, none from a menu or the command bar, which switch straight away.
    func cycleTabs(_ action: String, held: Int) {
        let pressed = ProcessInfo.processInfo.systemUptime
        guard let delta = Self.switcherDeltas[action] else { return }
        if switcher != nil {
            switcher?.move(delta)
            return
        }
        let everywhere = TabSwitcherScope.allSpaces(action: action, inCurrentSpace: store.settings.recentTabsInCurrentSpace)
        let tabs = openRecentTabs(everywhere: everywhere)
        guard !tabs.isEmpty else { return }
        let first = delta > 0 ? (tabs[0] == store.selectedTabID ? 1 % tabs.count : 0) : tabs.count - 1
        switcher = Switcher(tabs: tabs, highlighted: .init(first), labelsSpaces: TabSwitcherScope.labelsSpaces(action: action), hold: held & 3, everywhere: everywhere)
        guard held & 3 != 0 else { return commitSwitcher() }
        switcherOpenings += 1
        let opening = switcherOpenings
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(TabSwitcherReveal.wait(pressedAt: pressed, now: ProcessInfo.processInfo.systemUptime)))
            if let self, self.switcherOpenings == opening { self.switcher?.shown = true }
        }
    }

    /// MainWindowController.openRecentCards: a pinned tab whose page isn't loaded isn't open, nor a favorite closed with Ctrl+W.
    private func openRecentTabs(everywhere: Bool, closing: Set<UUID> = []) -> [UUID] {
        let cards = everywhere ? store.recentCardsInAllSpaces(limit: .max) : store.recentCards(in: store.focusedSpaceID, limit: .max)
        return cards.filter { card in
            card.panes.contains {
                RecentTabOrder.listsPane(selected: $0 == store.selectedTabID, pinned: store.isPinned($0), loaded: store.hasPage($0),
                                         closedWithCmdW: store.favoritesClosedWithCmdW.contains($0), closing: closing.contains($0))
            }
        }.prefix(Switcher.maxItems).map(\.opens)
    }

    /// MainWindowController.closeSwitcherCard, then TabSwitcher.closeSelected: the cards after it move up and the next recent
    /// tab fills the row.
    private func closeSwitcherCard() {
        guard let open = switcher, open.tabs.indices.contains(open.selected) else { return }
        let card = open.tabs[open.selected], panes = store.paneTabIDs(for: card)
        let closing = open.closing.union(panes)
        // One pane of a pinned split closes them all. The one the card goes to is last, so closing a split on screen doesn't
        // hop through its panes.
        let tabs = store.isPinned(card) ? [card] : panes.filter { $0 != card } + [card]
        switcher?.closing = closing
        // One Ctrl+Shift+T brings all a split's tabs back.
        if tabs.count > 1 { store.keepClosedPicks(tabs, front: store.selectedTabID.flatMap { tabs.contains($0) ? $0 : nil }) }
        for tab in tabs { close(tab, commandW: true) }
        let left = openRecentTabs(everywhere: open.everywhere, closing: closing)
        guard let next = TabSwitcherKeys.selection(afterClosing: open.selected, count: left.count) else { return switcher = nil }
        switcher?.slide = .init(n: (open.slide?.n ?? 0) + 1, places: SwitcherCloseSlide.places(before: open.tabs, after: left))
        switcher?.tabs = left
        switcher?.highlighted = .init(next)
    }

    /// "Leave site?" is up on a page it closes: it goes, so as not to be in front of the question.
    func switcherAsks(on page: UUID) {
        if switcher?.closing.contains(page) == true { switcher = nil }
    }

    func commitSwitcher(at index: Int? = nil) {
        guard let open = switcher else { return }
        switcher = nil
        let chosen = index ?? open.selected
        guard open.tabs.indices.contains(chosen), store.item(open.tabs[chosen]) != nil, open.tabs[chosen] != store.selectedTabID else { return }
        let space = store.focusedSpaceID
        store.selectTab(open.tabs[chosen])
        if TabSwitcherRing.rings(changedSpace: store.focusedSpaceID != space, ringsAcrossSpaces: store.settings.tabSwitcherRingsAcrossSpaces) { switcherRing = open.tabs[chosen] }
    }

    /// Every key is the switcher's while it is open. `code`: the engine's, `modifiers`: cra_shell_key's.
    func switcherKey(code: Int, modifiers: Int) {
        let press = DesktopKeys.Press(code: code, ctrl: modifiers & 1 != 0, alt: modifiers & 2 != 0, shift: modifiers & 4 != 0)
        if let press, let own = bindings.actions.first(where: { action in
            Self.switcherDeltas[action.id] != nil && action.shortcuts.contains { DesktopKeys.press(for: $0) == press }
        }), let delta = Self.switcherDeltas[own.id] {
            switcher?.move(delta)
            return
        }
        if let press, let hold = switcher?.hold,
           DesktopKeys.closesCard(press, holding: hold & 1 != 0, hold & 2 != 0, presses: bindings.action("closeTab")?.shortcuts.map { DesktopKeys.press(for: $0) } ?? []) {
            // Held down, it closes one tab, not a row of them.
            if modifiers & 8 == 0 { closeSwitcherCard() }
            return
        }
        // The Mac's codes for the same keys.
        let mac: [Int: UInt16] = [0x09: 48, 0xC0: 50, 0x27: 124, 0x25: 123, 0x1B: 53, 0x0D: 36]
        switch mac[code].flatMap({ TabSwitcherKeys.action(keyCode: $0, shift: modifiers & 4 != 0) }) {
        case .move(let delta): switcher?.move(delta)
        case .commit: commitSwitcher()
        case .cancel: switcher = nil
        case nil: break
        }
    }

    /// A modifier was let go; `modifiers`: those still held.
    func released(modifiers: Int) {
        if let switcher, switcher.hold & modifiers != switcher.hold { commitSwitcher() }
        if modifiers & 1 == 0 { finishPicking() }
    }
}
