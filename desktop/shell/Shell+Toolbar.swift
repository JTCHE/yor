import CraCore
import Foundation

/// "Hide the toolbar until you need it" (ToolbarAutoHide), for the page, a Peek and a Little Window: DesktopFloatingBar decides.
extension Shell {
    struct FloatBar: Encodable, Equatable {
        var out: Bool
        /// Its slide in and out, in milliseconds.
        var ms: [Double]
        /// It is the title bar, and not a page's.
        var title: Bool?
    }

    private var barShown: DesktopFloatingBar.Shown {
        let tab = store.selectedTabID.flatMap { store.item($0) }, page = shownPage
        return .init(littleCard: little?.isCard, peek: shownPeek != nil, url: tab?.isEmptyTab == false && !homeShown ? tab?.tab?.url : nil,
                     panes: tab.map { store.paneTabIDs(for: $0.id).count } ?? 1, pageFullscreen: page.flatMap { shared.taken[$0]?.hasScreen } == true,
                     titled: ShellState.windowButtons == .windows && !store.window(window).fullScreen)
    }

    var floatsKind: DesktopFloatingBar.Kind? { DesktopFloatingBar.kind(store.settings, barShown) }
    var hidesTitle: Bool { DesktopFloatingBar.hidesTitle(store.settings, barShown) }
    /// The first launch has the whole window, without its sidebar.
    var buttonsInSidebar: Bool {
        DesktopWindowButtons.areInSidebar(store.settings, titled: barShown.titled, hasSidebar: little == nil && panel == nil && !(showsSheets && importFlow?.onboarding != nil))
    }
    /// The page's own, under a Peek as well: it has not moved.
    var floatsWindowBar: Bool {
        var shown = barShown
        shown.peek = false
        return DesktopFloatingBar.kind(store.settings, shown) == .window
    }

    var floatBar: FloatBar? {
        _ = toolbarTurn
        return floatsKind.map { kind in FloatBar(out: toolbar.out, ms: DesktopFloatingBar.slide(atOnce: kind == .window && store.settings.revealToolbarAtOnce), title: kind == .title ? true : nil) }
    }

    /// What hangs from the bar, or edits the address in it.
    private var barHeld: Bool {
        guard floatsKind != .little else { return commandBar.isOpen || little?.menuOpen == true || little?.extensionsOpen == true }
        return sidebarHeld || hangs
    }

    /// The site's controls, a permission it asks for, or its address being changed.
    private var hangs: Bool { siteControls || permissionState != nil || (commandBar.isOpen && commandBar.mode == .editURL) }

    func barArea(_ command: ShellCommand) -> Bool {
        guard let x = command.x, let y = command.y, let width = command.width, let height = command.height, let bar = command.n else { return false }
        barArea = (CGRect(x: x, y: y, width: width, height: height), Double(bar))
        return true
    }

    func lookAtToolbar(_ command: ShellCommand) {
        guard floatsKind != nil, let area = barArea, let x = command.x, let y = command.y, let width = command.width, let height = command.height, let n = command.n else { return }
        var now = toolbar
        now.look(.init(point: CGPoint(x: x, y: y), window: CGSize(width: width, height: height), pressed: n & 1 != 0, over: n & 2 != 0, active: n & 4 != 0),
                 card: area.page, barHeight: area.height, held: barHeld, now: ProcessInfo.processInfo.systemUptime)
        keep(now)
    }

    func toolbarAway() {
        var now = toolbar
        now.resignedActive()
        keep(now)
    }

    /// The bar after anything changed.
    func settleToolbar() {
        var now = toolbar
        now.present(floatsKind, atOnce: store.settings.revealToolbarAtOnce, titleWait: store.settings.titleBarWait)
        if floatsKind == .window, hangs { now.bringOut() }
        keep(now)
    }

    private func keep(_ now: DesktopFloatingBar) {
        let changed = now.out != toolbar.out
        toolbar = now
        if changed { toolbarTurn += 1 }
    }
}
