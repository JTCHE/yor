import CraCore
import Foundation

/// The sidebar's width, and the hidden sidebar over the page (DesktopFloating), as MainWindowController runs them.
extension Shell {
    struct FloatingState: Encodable, Equatable {
        /// It is there at once, without sliding.
        var placed: Bool
        /// The white of the line inside a dark one's edge.
        var edge: Double
        /// The spring it comes out on: stiffness, damping, initial velocity (FloatingSidebarSpring).
        var spring: [Double]
        /// How far in it rests, and its corners.
        var margin: Double
        var corner: Double
    }

    var presentation: SidebarPresentation { .init(sidebarVisible: sidebarVisible || library.page != nil, hasSelectedTab: store.selectedTabID != nil,
                                                               homePageFillsWindow: HomePage.fillsEmptyWindow(opens: store.settings.newTabOpens)) }

    var floatingState: FloatingState? {
        _ = floatingTurn
        guard floating.out, !sidebarVisible, library.page == nil else { return nil }
        let place = floatingPlace, margin = place.margin, spring = FloatingSidebarSpring.reveal(travel: sidebarWidth + margin)
        return .init(placed: floating.placed, edge: SidebarBackdrop.floatingEdgeAlpha(dark: true, enabled: store.settings.floatingSidebarOutline),
                     spring: [spring.stiffness, spring.damping, spring.initialVelocity], margin: margin, corner: place.corner(card: appearance?.corner ?? DesktopAppearance.cardRadius))
    }

    var floatingPlace: DesktopFloating.Place {
        .init(side: store.settings.sidebarSide, pageMargin: store.settings.pageMargin, fills: appearance?.fills == true)
    }

    /// A dialog covers the window.
    private var sheetUp: Bool { sheetOpen || asking != nil }

    /// The floating sidebar after anything changed.
    func settleFloating() {
        var now = floating
        now.present(presentation.mode)
        if sheetUp, !sheetWasUp { now.sheetCameUp(heldOpen: presentation.mode == .heldOpen) }
        sheetWasUp = sheetUp
        keep(now)
    }

    func run(floating command: ShellCommand) -> Bool {
        switch command.do {
        // `n`: 1 a button is held, 2 this window is the topmost there, 4 it is the one in use, 8 it is a finger, 16 it came in from an edge, there.
        case .pointer:
            guard let x = command.x, let y = command.y, let width = command.width, let height = command.height, let n = command.n else { return false }
            var now = floating
            if n & 16 != 0 {
                now.swipedIn(from: CGPoint(x: x, y: y), window: CGSize(width: width, height: height), sheet: sheetUp, place: floatingPlace)
                keep(now)
                return true
            }
            now.look(.init(point: CGPoint(x: x, y: y), window: CGSize(width: width, height: height), pressed: n & 1 != 0, over: n & 2 != 0, active: n & 4 != 0, finger: n & 8 != 0),
                     sidebarWidth: sidebarWidth,
                     keepOut: .init(siteControlsOpen: siteControls, addressOpen: commandBar.isOpen && commandBar.mode == .editURL,
                                    popoverOpen: sidebarHeld || folderPreviewState != nil || sitePreview != nil || themeEditor != nil || makingSpace),
                     mayRetract: presentation.mayRetract, sheet: sheetUp, place: floatingPlace, now: ProcessInfo.processInfo.systemUptime)
            keep(now)
            if n & 8 == 0 { lookAtToolbar(command) }
        case .pointerAway:
            toolbarAway()
            var now = floating
            now.resignedActive(mayRetract: presentation.mayRetract)
            keep(now)
        case .sidebarHold: sidebarHeld = command.on == true
        case .sidebarResize:
            switch command.title {
            case "begin":
                resizing = SidebarResize(startWidth: sidebarWidth)
                hiddenByResize = false
            case "drag":
                guard let by = command.x, var drag = resizing else { return false }
                let outcome = drag.update(translation: store.settings.sidebarSide.place(dx: by), speed: command.y ?? 0)
                resizing = drag
                switch outcome {
                case .hidden where !sidebarVisible && !hiddenByResize: sidebarWidth = SidebarWidth.minimum
                case .hidden:
                    sidebarWidth = drag.startWidth
                    if sidebarVisible {
                        store.chooseSidebar(visible: false, window: window)
                        hiddenByResize = true
                    }
                case .width(let width):
                    sidebarWidth = width
                    if hiddenByResize {
                        hiddenByResize = false
                        store.chooseSidebar(visible: true, window: window)
                    }
                }
            case "end":
                guard resizing != nil else { return false }
                resizing = nil
                // Arc's tip, the first time a drag hides it.
                if hiddenByResize, !UserDefaults.standard.bool(forKey: "hasHiddenSidebarWithGesture") {
                    UserDefaults.standard.set(true, forKey: "hasHiddenSidebarWithGesture")
                    let keys = shortcut("toggleSidebar")?.display ?? "Ctrl+S"
                    toast(L10n.tr("You can use \(keys) to easily show and hide your Sidebar!"), keys: keys)
                }
                hiddenByResize = false
                store.prefs.sidebarWidth = sidebarWidth
            case "reset":
                sidebarWidth = SidebarResize.doubleClickWidth
                store.prefs.sidebarWidth = sidebarWidth
            default: return false
            }
        default: return false
        }
        return true
    }

    /// Reveal Tab in Sidebar (`revealCurrentTab`): the keyboard goes to the docked sidebar's rows, or the hidden one comes out.
    func revealTab() {
        if keyRing != nil { return keyRing = nil }
        library.leave()
        let open = store.selectedTabID.map { store.splitContaining($0)?.id ?? $0 }
        if let open, !(floating.out && floating.byKey) { store.revealInSidebar(open, window: window) }
        if SidebarKeyRing.starts(addressInSidebar: true, sidebarDocked: sidebarVisible), !commandBar.isOpen {
            keyRing = open.map(SidebarKeyRing.Stop.item) ?? SidebarKeyRing.start(in: ringStops, open: [])
        } else if open != nil {
            bringSidebarOut()
        }
        reveals += 1
    }

    /// The hidden sidebar comes out for what is asked of it, and stays while that is up.
    func bringSidebarOut() {
        var now = floating
        now.revealByKey(now: ProcessInfo.processInfo.systemUptime)
        keep(now)
    }

    /// Esc, when it brought back a sidebar a key had brought out.
    func escapeFloating() -> Bool {
        var now = floating
        guard now.escape() else { return false }
        keep(now)
        return true
    }

    private func keep(_ now: DesktopFloating) {
        let changed = now != floating
        floating = now
        if changed { floatingTurn += 1 }
    }
}
