import Foundation

/// Picture in Picture on Windows and Linux: when a tab's video goes into its window and comes back, as BrowserManager has
/// it on the Mac (show, leaveTab, returnToTab, requestPictureInPicture). The engine asks the page and tells what came of it.
public struct DesktopPictureInPicture: Sendable {
    /// What a window has on screen.
    public struct Screen: Equatable, Sendable {
        public var space: UUID
        public var tabs: Set<UUID>
        /// The window is out of sight: other programs over it, minimized, another desktop (windowVisibilityChanged).
        public var covered: Bool
        public init(space: UUID, tabs: Set<UUID>, covered: Bool = false) { (self.space, self.tabs, self.covered) = (space, tabs, covered) }
        var seen: Set<UUID> { covered ? [] : tabs }
    }

    /// What the engine is asked for.
    public enum Ask: Equatable, Sendable {
        /// The page: has it a video to take?
        case look(UUID, automatic: Bool)
        /// The page, as a user gesture: its video goes out.
        case request(UUID, automatic: Bool)
        /// Its frames, for a player in one.
        case frames(UUID, automatic: Bool)
        /// The video goes back into its page.
        case exit(UUID)
        /// A call went out of sight: its page's own handler, in a window Chromium opens for it. It says "asked", or not.
        case call(UUID)
        /// And is shown again, which closes that window.
        case callShown(UUID)
        /// `waited` in two seconds: a call left as a video comes home waits for its window to close (#1044).
        case later
    }

    /// The page whose video is in the window: Chromium has one for all.
    public private(set) var inside: UUID?
    private var last: (page: UUID, space: UUID)?
    private var automatic = false
    private enum Asked { case byHand, leaving, leavingRequested }
    private var asked: [UUID: Asked] = [:]
    private var screens: [UUID: Screen] = [:]
    /// Calls whose window Chromium may have opened.
    private var calls: Set<UUID> = []
    private var waiting: Set<UUID> = []
    private var lastSpaces: [UUID: UUID] = [:]

    public init() {}

    public func isOnScreen(_ page: UUID) -> Bool { screens.values.contains { $0.seen.contains(page) } }

    /// What the windows show now. `leaves`: whether a tab's page may be asked as it goes out of sight: it is still there,
    /// and its site and the settings allow it; the second, true when its window was covered. `isCall`: it uses the camera or microphone.
    public mutating func shows(_ now: [UUID: Screen], alsoOnSpaceSwitch: Bool, isCall: (UUID) -> Bool = { _ in false }, leaves: (UUID, Bool) -> Bool) -> [Ask] {
        guard now != screens else { return [] }
        let before = screens, wasShown = before.values.reduce(into: Set<UUID>()) { $0.formUnion($1.seen) }
        screens = now
        let shown = now.values.reduce(into: Set<UUID>()) { $0.formUnion($1.seen) }
        for screen in now.values { for tab in screen.tabs { lastSpaces[tab] = screen.space } }
        var asks: [Ask] = []
        for tab in shown.subtracting(wasShown) {
            // Past the request its window may still come: `entered` sends it home.
            if asked[tab] == .leaving { asked[tab] = nil }
            if inside == tab, automatic { asks.append(.exit(tab)) }
            if calls.remove(tab) != nil { asks.append(.callShown(tab)) }
        }
        for (window, screen) in before {
            // A window that closed isn't a tab left behind.
            guard let to = now[window]?.space,
                  AutoPictureInPictureMoment.opensOnLeaving(from: screen.space, to: to, alsoOnSpaceSwitch: alsoOnSpaceSwitch) else { continue }
            for tab in screen.seen.subtracting(shown) where inside != tab && leaves(tab, now[window]?.covered == true) {
                asked[tab] = .leaving
                if isCall(tab) {
                    if AutoPictureInPictureMoment.callWaitsForWindow(isCall: true, videoComesHome: asks.contains { if case .exit = $0 { true } else { false } }) {
                        waiting.insert(tab)
                        asks.append(.later)
                    } else {
                        calls.insert(tab)
                        asks.append(.call(tab))
                    }
                } else {
                    asks.append(.look(tab, automatic: true))
                }
            }
        }
        return asks
    }

    /// View ▸ Picture in Picture: out, or back when it is out.
    public mutating func toggle(_ page: UUID) -> Ask {
        if inside == page { return .exit(page) }
        asked[page] = .byHand
        return .look(page, automatic: false)
    }

    /// What the page said to a look. `audible`: it plays sound; leaving a quiet page takes nothing from its frames, not even
    /// the gesture, which would let it open pop-ups (#357).
    public mutating func answered(_ page: UUID, _ words: String?, audible: Bool) -> Ask? {
        guard let how = asked[page], how != .leavingRequested else { return nil }
        let automatic = how == .leaving
        if words == "uncalled" {
            // No handler of its own: its video, if it has one.
            calls.remove(page)
            return .look(page, automatic: true)
        }
        if words == "asked" {
            asked[page] = nil
            return nil
        }
        switch PictureInPictureRequest.step(after: .init(words)) {
        case .request:
            if automatic { asked[page] = .leavingRequested }
            return .request(page, automatic: automatic)
        case .frames where !automatic || audible:
            if automatic { asked[page] = .leavingRequested }
            return .frames(page, automatic: automatic)
        case .frames, .done, .report:
            asked[page] = nil
            return nil
        }
    }

    public mutating func entered(_ page: UUID) -> Ask? {
        inside = page
        automatic = asked.removeValue(forKey: page) == .leavingRequested
        last = lastSpaces[page].map { (page, $0) }
        // The request from leaving the tab landed after the user came back.
        return automatic && isOnScreen(page) ? .exit(page) : nil
    }

    @discardableResult public mutating func left(_ page: UUID) -> [Ask] {
        guard inside == page else { return [] }
        (inside, automatic) = (nil, false)
        return waited()
    }

    /// The calls that waited, those still out of sight.
    public mutating func waited() -> [Ask] {
        let now = waiting.filter { !isOnScreen($0) && asked[$0] == .leaving }
        waiting = []
        calls.formUnion(now)
        return now.map { .call($0) }
    }

    /// "Back to tab" goes to the space the video came from (BrowserManager.bringToFront). Chromium closes the window first.
    public func home(of page: UUID) -> UUID? { last?.page == page ? last?.space : nil }

    /// The page is no more.
    public mutating func gone(_ page: UUID) {
        left(page)
        asked[page] = nil
        lastSpaces[page] = nil
        calls.remove(page)
        waiting.remove(page)
    }
}
