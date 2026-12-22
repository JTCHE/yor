import CraCore
import Foundation

/// What the interface draws of the tab switcher.
struct SwitcherState: Encodable, Equatable {
    struct Card: Encodable, Equatable { var id: UUID; var title: String; var url: String?; var space: String? }
    var cards: [Card]
    var selected: Int
    var dark: Bool
    /// The focused space's selection colour, as CSS.
    var highlight: String
}

/// Arc's ⌃Tab switcher (UI/TabSwitcher/TabSwitcher.swift): open while the shortcut's modifiers are held.
struct Switcher {
    /// TabSwitcherMetrics: how many cards.
    static let maxItems = 5

    var tabs: [UUID]
    var selected: Int
    var labelsSpaces: Bool
    /// Bits of cra_shell_key's modifiers; letting one go switches.
    var hold: Int
    var shown = false

    mutating func move(_ delta: Int) { selected = ((selected + delta) % tabs.count + tabs.count) % tabs.count }
}

extension Shell {
    static let switcherDeltas = ["recentTab": 1, "recentTabBackward": -1, "recentTabAllSpaces": 1, "recentTabAllSpacesBackward": -1]

    var switcherState: SwitcherState? {
        guard let switcher, switcher.shown, let theme = store.space(store.focusedSpaceID)?.theme.resolved(systemDark: shownDark) else { return nil }
        let dark = theme.isDark
        return SwitcherState(cards: switcher.tabs.compactMap { id in
            store.item(id).map { item in
                .init(id: id, title: item.displayTitle, url: item.tab?.url,
                      space: switcher.labelsSpaces ? store.spaceID(ofItem: id).flatMap(store.space).map { "\($0.emoji) \($0.title)" } : nil)
            }
        }, selected: switcher.selected, dark: dark, highlight: SwitcherHighlight(accent: theme.accentSource(systemDark: shownDark), dark: dark).css)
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
        let tabs = everywhere ? store.recentTabsInAllSpaces(limit: Switcher.maxItems) : store.recentTabs(in: store.focusedSpaceID, limit: Switcher.maxItems)
        guard !tabs.isEmpty else { return }
        let first = delta > 0 ? (tabs[0] == store.selectedTabID ? 1 % tabs.count : 0) : tabs.count - 1
        switcher = Switcher(tabs: tabs, selected: first, labelsSpaces: TabSwitcherScope.labelsSpaces(action: action), hold: held & 3)
        guard held & 3 != 0 else { return commitSwitcher() }
        switcherOpenings += 1
        let opening = switcherOpenings
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(TabSwitcherReveal.wait(pressedAt: pressed, now: ProcessInfo.processInfo.systemUptime)))
            if let self, self.switcherOpenings == opening { self.switcher?.shown = true }
        }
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
