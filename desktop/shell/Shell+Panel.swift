import CraCore
import Foundation

/// Settings, the import and the first launch in windows of their own, as on the Mac (SettingsWindowController, ImportFlow): a window
/// of the engine's that shows what a browser window's shell, its host, has open, and gives that shell what is done in it.
struct PanelWindow {
    enum Kind: String, CaseIterable, Encodable { case settings, importing }
    var kind: Kind
    var host: Shell
    /// The one in use: what is asked or said meanwhile is asked and said here.
    var active = true
}

extension PanelWindow.Kind {
    /// SettingsMetrics' window, and ImportFlow's.
    var size: CGSize { self == .settings ? CGSize(width: 864, height: 650) : CGSize(width: 928, height: 544) }
}

extension Shell {
    /// What this window has open that belongs in a window of its own.
    fileprivate var wantedPanels: [PanelWindow.Kind] {
        guard panel == nil, little == nil else { return [] }
        return (settingsPage == nil ? [] : [.settings]) + (importFlow == nil ? [] : [.importing])
    }

    var shareCraState: ShareCraState? { sharesCra ? .init() : nil }

    /// Drawn over the page, where the engine makes no such windows.
    var showsSheets: Bool { !shared.makesPanels }
    var sheetOpen: Bool { showsSheets && (settingsPage != nil || importFlow != nil) }
    /// The window of its panel in use, which has its dialogs and toasts.
    var saysInPanel: Bool { shared.windows.values.contains { $0.panel?.host === self && $0.panel?.active == true } }

    func state(of panel: PanelWindow) -> ShellState {
        let host = panel.host, space = store.focusedSpace
        return ShellState(window: window, incognito: false, standalone: true, elsewhere: [], focusedSpace: space.id, spaces: store.orderedSpaces.map {
            .init(id: $0.id, title: $0.title, emoji: $0.emoji, symbol: $0.symbol, palette: DesktopPalette(theme: $0.theme, systemDark: systemDark, forcedDark: forcedDark),
                  favoritesList: $0.favoritesContainerID, pinnedList: $0.pinnedContainerID, todayList: $0.todayContainerID, favorites: [], pinned: [], today: [])
        }, sidebar: false, sidebarWidth: 0, tracks: false, reveals: 0, toast: panel.active ? host.toastText : nil, makingSpace: false,
           settings: panel.kind == .settings ? host.settingsState : nil, forcedDark: forcedDark, downloads: .init(), peeks: [],
           importing: panel.kind == .importing ? host.importFlow?.state(systemDark: systemDark) : nil, panel: panel.kind.rawValue,
           dialog: panel.active ? host.asking.map { $0.dialog.look(held: $0.held) } : nil, profiles: host.profileRows, profileDialog: panel.active ? host.profileDialogState : nil, pops: 0,
           back: false, forward: false, loading: false, shareCra: panel.active ? host.shareCraState : nil)
    }

    /// What the window's own engine and interface say; the rest is for its host.
    func run(panel: PanelWindow, _ command: ShellCommand) -> Bool {
        switch command.do {
        case .activateWindow:
            self.panel?.active = true
            shared.became(active: true)
        case .deactivateWindow:
            self.panel?.active = false
            shared.became(active: false)
        case .texts: wantsTexts = true
        case .perform:
            guard let id = command.title, offers(id) else { return false }
            perform(id)
        case .windowMade, .windowFrame, .pointer, .pointerAway, .paneArea, .pageChanged, .pageCommitted, .pageGone, .pageNav, .sidebarHold, .launched: break
        default: return panel.host.run(command)
        }
        return true
    }

    /// A command of the app's given in it: the browser window runs it, in front.
    func perform(panel: PanelWindow, _ id: String, held: Int) {
        switch id {
        case "closeTab", "closeWindow": order("closeWindow")
        case "settings" where panel.kind == .settings: break
        default:
            // The first launch's has none yet.
            guard shared.windows[panel.host.window] === panel.host else { return }
            panel.host.perform(id, held: held)
            if !["undo", "redo"].contains(id), panel.host.wantedPanels.contains(panel.kind) { shared.bring(panel.host.window, from: self) }
        }
    }
}

extension Shared {
    private func made(_ kind: PanelWindow.Kind) -> Shell? { windows.values.first { $0.panel?.kind == kind } }

    func showPanel(_ kind: PanelWindow.Kind) { if let there = made(kind) { order("activateWindow", in: there.window) } }

    /// Makes the window of what was opened since, and closes that of what was closed. The app has one of each.
    func settlePanels() {
        guard makesPanels else { return }
        for shell in browsers.values {
            for kind in shell.wantedPanels where made(kind)?.panel?.host !== shell && panelsComing.first(where: { $0.value.kind == kind })?.value.host !== shell {
                if let there = made(kind), let host = there.panel?.host {
                    // Another window's: it goes to the page asked for, in front.
                    if kind == .settings, let page = shell.settingsPage {
                        _ = shell.run(settings: ShellCommand(do: .closeSettings))
                        host.within { host.open(settings: page) }
                    } else { shell.importFlow = nil }
                    order("activateWindow", in: there.window)
                    continue
                }
                let id = UUID()
                panelsComing[id] = PanelWindow(kind: kind, host: shell)
                ask(for: id, in: shell.window)
            }
        }
        for (id, shell) in windows {
            guard let panel = shell.panel, !panel.host.wantedPanels.contains(panel.kind), panelsLeaving.insert(id).inserted else { continue }
            // The first launch's window goes once the browser's is there (`arrived`).
            if windows[panel.host.window] == nil, store.prefs.windows.contains(where: { $0.id == panel.host.window }) { ask(for: panel.host.window, in: id) } else { order("closeWindow", in: id) }
        }
    }

    /// The first launch, in its own window before any other: `host` has no window until it is over.
    func openFirstLaunch(_ host: Shell) -> Shell { open(panel: PanelWindow(kind: .importing, host: host), as: UUID()) }

    func open(panel: PanelWindow, as id: UUID) -> Shell {
        let shell = Shell(self, window: id)
        shell.panel = panel
        windows[id] = shell
        return shell
    }

    /// The engine made a browser window: a first launch that is over has nothing more to show.
    func arrived(_ window: UUID) {
        for (id, shell) in windows where shell.panel?.host.window == window && panelsLeaving.contains(id) { order("closeWindow", in: id) }
    }

    /// The engine closed `window`. Its host is told, and a host takes its panels with it.
    func closed(panelsOf window: UUID, _ shell: Shell) {
        guard let panel = shell.panel else {
            for (id, other) in windows where other.panel?.host === shell { order("closeWindow", in: id) }
            return
        }
        windows[window] = nil
        panelsLeaving.remove(window)
        guard windows[panel.host.window] === panel.host else { return }
        let command = ShellCommand(do: panel.kind == .settings ? .closeSettings : .importing, title: "close")
        _ = panel.host.within { panel.host.run(command) }
    }
}
