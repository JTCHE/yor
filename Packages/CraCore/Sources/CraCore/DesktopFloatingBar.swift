#if canImport(CoreGraphics)
import CoreGraphics
#else
import Foundation
#endif
import Foundation

/// The bar that hides until it is needed [ToolbarAutoHide], on Windows and Linux: over a page alone, a Peek or a Little
/// Window's page, and the strip with the window's buttons where no bar has them. Places are the interface's, from the window's top left corner.
public struct DesktopFloatingBar: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case window, peek, little, title }

    /// How long the pointer may be asked to rest at the top before the title bar comes out, in milliseconds
    /// (`AppSettings.titleBarWait`): a site's own menus and tabs are up there, and a pointer on its way to them passes.
    public static let titleWaits: ClosedRange<Double> = 0...500

    /// What the window shows that decides whether its bar floats.
    public struct Shown: Equatable, Sendable {
        /// A Little Window, and whether it is only the command bar.
        public var littleCard: Bool?
        public var peek: Bool
        /// The open tab's address; none for a tab with no page yet, or no tab.
        public var url: String?
        public var panes: Int
        public var pageFullscreen: Bool
        /// The window has buttons of its own at its top: not the Mac's circles, nor while it fills the screen.
        public var titled: Bool

        public init(littleCard: Bool? = nil, peek: Bool = false, url: String? = nil, panes: Int = 1, pageFullscreen: Bool = false, titled: Bool = false) {
            (self.littleCard, self.peek, self.url, self.panes, self.pageFullscreen, self.titled) = (littleCard, peek, url, panes, pageFullscreen, titled)
        }
    }

    /// Whether the page has the title bar's room. A toolbar has the window's buttons in it, or floats where they would come out;
    /// a tab with no page keeps the title bar, as it keeps its toolbar.
    public static func hidesTitle(_ settings: AppSettings, _ shown: Shown) -> Bool {
        settings.windowButtons == .hidden && !settings.showToolbar && shown.titled && shown.littleCard == nil && shown.url != nil && !shown.pageFullscreen
    }

    /// Which bar floats. A Peek comes before the page it is over.
    public static func kind(_ settings: AppSettings, _ shown: Shown) -> Kind? {
        if let card = shown.littleCard {
            return ToolbarAutoHide.littleWindowFloats(enabled: settings.autoHideLittleWindowToolbar, card: card, peek: false, pageFullscreen: shown.pageFullscreen,
                                                      devToolsOpen: false, pageInOwnWindow: false) ? .little : nil
        }
        if shown.peek, ToolbarAutoHide.peekFloats(enabled: settings.autoHidePeekToolbar, hasBar: true, pageFullscreen: shown.pageFullscreen, devToolsOpen: false, pageInOwnWindow: false) {
            return .peek
        }
        if hidesTitle(settings, shown) { return .title }
        if shown.peek { return nil }
        guard let url = shown.url else { return nil }
        return ToolbarAutoHide.floats(enabled: settings.hidesToolbar(above: url), toolbarShown: settings.showToolbar, panes: shown.panes, developerBar: false,
                                      devToolsOpen: false, pageFullscreen: shown.pageFullscreen) ? .window : nil
    }

    private var tracker = ToolbarAutoHideTracker()
    private var kind: Kind?
    public var out: Bool { kind != nil && tracker.shown }

    public init() {}

    /// `kind`'s bar is the one that floats now, with no waits for `atOnce`, and the title bar's after `titleWait` milliseconds. Another one starts out of sight.
    public mutating func present(_ now: Kind?, atOnce: Bool = false, titleWait: Double = AppSettings().titleBarWait) {
        if now != kind { tracker.reset() }
        kind = now
        tracker.revealWait = now == .title ? titleWait / 1000 : ToolbarAutoHide.revealWait(atOnce: atOnce && now == .window)
        tracker.hideDelay = ToolbarAutoHide.hideDelay(atOnce: atOnce && now == .window)
    }

    /// The slide in and out, in milliseconds.
    public static func slide(atOnce: Bool) -> [Double] {
        [ToolbarAutoHide.revealDuration(atOnce: atOnce), ToolbarAutoHide.hideDuration(atOnce: atOnce)].map { ($0 * 1000).rounded() }
    }

    /// The pointer over the window whose page is at `card`; `held` keeps the bar out: something hangs from it, or it is being used.
    public mutating func look(_ look: DesktopFloating.Look, card: CGRect, barHeight: Double, held: Bool, now: TimeInterval) {
        guard kind != nil else { return }
        // Arc's window has 10 pt over its page. Windows' buttons take more: what is beside them is not the page's top.
        let above = kind == .window || kind == .title ? min(card.minY, CGFloat(PageMargin.arc)) : 0
        let flip = { (r: CGRect) in CGRect(x: r.minX, y: look.window.height - r.maxY, width: r.width, height: r.height) }
        let container = CGRect(x: card.minX, y: card.minY - above, width: card.width, height: card.height + above)
        var at = ToolbarAutoHide.classify(CGPoint(x: look.point.x, y: look.window.height - look.point.y), card: flip(card), container: flip(container), barHeight: CGFloat(barHeight), shown: tracker.shown)
        // Another window is over it, or the pointer is another app's.
        if !look.over, !look.active || (kind != .window && kind != .title) { at = .away }
        tracker.sample(at, held: held || (tracker.shown && look.pressed), at: now)
    }

    /// Something hangs from it, or edits the address in it.
    public mutating func bringOut() {
        guard kind != nil, !tracker.shown else { return }
        tracker.bringOut()
    }

    /// Another app is in front.
    public mutating func resignedActive() {
        tracker.reset()
    }
}
