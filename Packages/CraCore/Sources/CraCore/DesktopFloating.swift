#if canImport(CoreGraphics)
import CoreGraphics
#else
import Foundation
#endif
import Foundation

/// The hidden sidebar coming out over the page and going back, on Windows and Linux: what `FloatingSidebarController` does
/// with the pointer on the Mac, by the same rules (`FloatingSidebarGeometry`, `FloatingSidebarOffEdge`, `FloatingSidebarKeepOut`).
/// Points are in the window, y downward.
public struct DesktopFloating: Equatable {
    /// One look at the pointer.
    public struct Look: Equatable, Sendable {
        public var point: CGPoint
        public var window: CGSize
        /// A button is held.
        public var pressed: Bool
        /// No other window covers this one there.
        public var over: Bool
        /// The window is the one in use.
        public var active: Bool
        /// A finger's place, not the mouse's.
        public var finger: Bool

        public init(point: CGPoint, window: CGSize, pressed: Bool = false, over: Bool = true, active: Bool = true, finger: Bool = false) {
            (self.point, self.window, self.pressed, self.over, self.active, self.finger) = (point, window, pressed, over, active, finger)
        }
    }

    /// Where the settings put it: its side, and how far in the page is, whose margin the pointer reaches it from.
    public struct Place: Equatable, Sendable {
        public var side: SidebarSide
        public var pageMargin: Double
        /// The page fills the window (`CardFill`).
        public var fills: Bool

        public init(side: SidebarSide = .left, pageMargin: Double = PageMargin.arc, fills: Bool = false) {
            (self.side, self.pageMargin, self.fills) = (side, pageMargin, fills)
        }

        /// How far from the window's edges it rests, and its corners.
        public var margin: Double { Double(FloatingSidebarGeometry.rest(pageMargin: pageMargin, fillsWindow: fills)) }
        public func corner(card: Double) -> Double {
            Double(FloatingSidebarGeometry.cornerRadius(rest: CGFloat(margin), cardInset: CGFloat(PageMargin.inset(margin: pageMargin, fillsWindow: fills)), cardRadius: CGFloat(card)))
        }

        /// Where it rests, in the window.
        public func frame(width: Double, window: CGSize) -> CGRect {
            side.place(CGRect(x: margin, y: margin, width: width, height: Double(window.height) - 2 * margin), in: CGRect(origin: .zero, size: window))
        }
    }

    public private(set) var out = false
    /// It didn't slide out: a window with no tab holds it there (`FloatingSidebarController.showInPlace`).
    public private(set) var placed = false
    public private(set) var byKey = false
    private var hidden = false
    private var revealedAt: TimeInterval?
    private var dwell = FloatingSidebarRevealDwell()
    private var offEdge = FloatingSidebarOffEdge()
    private var last: Look?
    /// A finger brought it out: the mouse, wherever it rests, has no say until it moves.
    private var mouse: Mouse?
    private enum Mouse { case unseen, at(CGPoint) }
    /// How near the window's edge a finger that brings it out starts: the page's own margin is too thin for one.
    public static let fingerEdge = 24.0

    public init() {}

    public static func == (a: Self, b: Self) -> Bool { a.out == b.out && a.placed == b.placed && a.byKey == b.byKey && a.hidden == b.hidden }

    /// Whether the pointer decides anything.
    public var tracks: Bool { hidden }

    /// The window shows its sidebar this way now.
    public mutating func present(_ mode: SidebarPresentation.Mode) {
        hidden = mode != .docked
        switch mode {
        case .docked: hide()
        case .heldOpen: if !out { (out, placed) = (true, true) }
        case .hidden: break
        }
    }

    /// - Parameters:
    ///   - keepOut: what hangs from the sidebar; `revealedByKey` is worked out here.
    ///   - mayRetract: `SidebarPresentation.mayRetract`.
    ///   - sheet: a dialog is up over the window.
    ///   - wait: none here, unlike Arc's 0.1 s on the Mac: it comes out as the pointer reaches the edge.
    public mutating func look(_ look: Look, sidebarWidth: Double, keepOut: FloatingSidebarKeepOut = .init(), mayRetract: Bool = true,
                              sheet: Bool = false, wait: TimeInterval = 0, place: Place = .init(), now: TimeInterval) {
        if let mouse, !look.finger {
            switch mouse {
            case .unseen: self.mouse = .at(look.point)
                return
            case .at(let point) where point == look.point: return
            case .at: self.mouse = nil
            }
        }
        last = look
        guard hidden else { return }
        if look.finger {
            // One that touches the page sends it back; it never comes out for less than a swipe.
            if out, mayRetract, look.pressed, !place.frame(width: sidebarWidth, window: look.window).contains(look.point),
               !keepOut.staysOut(now: Date(timeIntervalSinceReferenceDate: now)) { hide() }
            return
        }
        let bounds = CGRect(origin: .zero, size: look.window), width = CGFloat(sidebarWidth)
        if !out {
            guard FloatingSidebarGeometry.pointerMayReveal(capturing: false, sheetOpen: sheet) else { return rest() }
            let inside = bounds.contains(look.point)
            let strip = FloatingSidebarGeometry.shouldReveal(at: look.point, in: bounds, edgeToEdge: place.fills, side: place.side, pageMargin: place.pageMargin) && (inside ? look.over : look.active)
            var thrown = false
            if look.active {
                // "Without waiting" holds for a pointer that flew past the edge too, onto the screen beside.
                let step = offEdge.sample(look.point, in: bounds, sidebarWidth: width, side: place.side, at: now)
                thrown = step == .reveal || (wait <= 0 && step == .waiting)
            } else { offEdge.reset() }
            dwell.wait = wait
            if dwell.sample(inStrip: strip, at: now) || thrown { show() }
            return
        }
        let panel = place.frame(width: sidebarWidth, window: look.window)
        if look.pressed, mayRetract, FloatingSidebarKeepOut.revealEnds(by: .click(look.point), openedByKey: byKey, panelFrame: panel) { return hide() }
        guard mayRetract else { return }
        var keepOut = keepOut
        let clock = { Date(timeIntervalSinceReferenceDate: $0) }
        keepOut.revealedByKey = FloatingSidebarKeepOut.revealHolds(since: revealedAt.map(clock), now: clock(now), pointer: look.point, panelFrame: panel)
        guard !keepOut.staysOut(now: clock(now)) else { return }
        if FloatingSidebarGeometry.shouldHide(at: look.point, in: bounds, sidebarWidth: width, pressedMouseButtons: look.pressed ? 1 : 0,
                                              edgeToEdge: place.fills, side: place.side, pageMargin: place.pageMargin)
            || (!look.pressed && !look.active && !look.over) { hide() }
    }

    /// Reveal Current Tab with the sidebar hidden: out, or back when it was what brought it out.
    public mutating func revealByKey(now: TimeInterval) {
        guard hidden else { return }
        if out, FloatingSidebarKeepOut.revealPressSlidesBack(revealOut: byKey) { return hide() }
        show()
        (byKey, revealedAt) = (true, now)
    }

    /// A finger came in from the window's edge at `start`: out it comes, on its side, until one touches the page.
    public mutating func swipedIn(from start: CGPoint, window: CGSize, sheet: Bool = false, place: Place = .init()) {
        guard hidden, !out, !sheet, place.side.place(start, in: CGRect(origin: .zero, size: window)).x <= Self.fingerEdge else { return }
        show()
        mouse = .unseen
    }

    /// Esc; whether it was the sidebar's.
    public mutating func escape() -> Bool {
        guard out, FloatingSidebarKeepOut.revealEnds(by: .escape, openedByKey: byKey, panelFrame: nil) else { return false }
        hide()
        return true
    }

    /// Another window or app came to the front: out with the pointer beside the window, it goes.
    public mutating func resignedActive(mayRetract: Bool) {
        guard out, mayRetract, let last, !CGRect(origin: .zero, size: last.window).contains(last.point) else { return }
        hide()
    }

    /// A dialog came up over the window (`FloatingSidebarUnderSheet.hidesSidebar`).
    public mutating func sheetCameUp(heldOpen: Bool) {
        if FloatingSidebarUnderSheet.hidesSidebar(askedFromSidebar: false, heldOpen: heldOpen) { hide() }
    }

    private mutating func show() {
        (out, placed, byKey, revealedAt, mouse) = (true, false, false, nil, nil)
        rest()
    }

    private mutating func hide() {
        (out, placed, byKey, revealedAt, mouse) = (false, false, false, nil, nil)
        rest()
    }

    private mutating func rest() {
        dwell.reset()
        offEdge.reset()
    }
}
