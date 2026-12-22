import Foundation

/// The sidebar's player on Windows and Linux: which tabs have a card and what it shows, as NowPlaying and BrowserManager
/// have it on the Mac. A card is in the window that has its tab's page.
public struct DesktopPlayer: Equatable, Sendable {
    public struct Entry: Equatable, Sendable, Identifiable {
        public let id: UUID
        public var playing: Bool
        /// The page takes these (else the buttons are dimmed).
        public var hasPrevious = false
        public var hasNext = false
        /// A video plays: the card offers Picture in Picture.
        public var hasVideo = false
        /// The tab's media volume, 0...1.
        public var volume = 1.0
        /// The tab is in a call (#1054).
        public var call: PlayerCall?
        /// What the page plays, read for the player with artwork (DesktopIsland).
        public var media: NowPlayingMedia?
        public var clock: NowPlayingClock?
        /// It plays outside its document (#1188).
        var outside = false
        public init(id: UUID, playing: Bool, hasVideo: Bool = false) { (self.id, self.playing, self.hasVideo) = (id, playing, hasVideo) }
    }

    /// What the shell does next.
    public enum Step: Equatable, Sendable {
        case nothing
        /// Asks the page for what its buttons need.
        case read
        /// Calls `ended` with this number after PlayerCardSession.endedDelay.
        case endsLater(Int)
    }

    /// Every tab that played sound since it loaded, oldest first.
    public private(set) var entries: [Entry] = []
    private var onScreen: Set<UUID> = []
    private var carded: Set<UUID> = []
    private var pictureInPicture: Set<UUID> = []
    private var awaiting: Set<UUID> = []
    private var sessions: [UUID: PlayerCardSession] = [:]
    private var capturing: Set<UUID> = []
    /// Cards a call made, gone with it.
    private var callCards: Set<UUID> = []
    private var ending: [UUID: Int] = [:]
    private var endings = 0

    public init() {}

    public func entry(_ id: UUID) -> Entry? { entries.first { $0.id == id } }

    /// The cards, oldest first: Arc puts the newest in front. `playerOn`: Settings ▸ Design ▸ Sidebar player (#1317).
    public func shown(playerOn: Bool) -> [Entry] {
        let ids = Set(SidebarPlayerCards.shown(entries.map(\.id), onScreen: onScreen, pictureInPicture: pictureInPicture, playerOn: playerOn,
                                               carded: carded, awaitingPictureInPicture: awaiting))
        return entries.filter { ids.contains($0.id) }
    }

    /// The tabs in the windows' panes.
    public mutating func shows(_ tabs: Set<UUID>) {
        guard tabs != onScreen else { return }
        onScreen = tabs
        settle()
    }

    /// The page's media session changed (browser(_:didChangeMediaSessionState:controllable:)).
    public mutating func session(_ id: UUID, _ state: PlayerCardSession.State, controllable: Bool) -> Step {
        switch sessions[id, default: .init()].update(state, controllable: controllable) {
        case .none: return .nothing
        case .show(let playing):
            ending[id] = nil
            callCards.remove(id)
            if entry(id) != nil { update(id) { $0.playing = playing } } else if playing { add(.init(id: id, playing: true)) } else { return .nothing }
            return playing ? .read : .nothing
        case .removeLater:
            guard entry(id) != nil else { return .nothing }
            // A call keeps its card while it lasts.
            if capturing.contains(id) {
                callCards.insert(id)
                return .nothing
            }
            guard ending[id] == nil else { return .nothing }
            update(id) { $0.playing = false }
            endings += 1
            ending[id] = endings
            return .endsLater(endings)
        }
    }

    /// The wait `number` is over, unless something played since.
    public mutating func ended(_ id: UUID, _ number: Int) {
        guard ending[id] == number else { return }
        remove(id)
    }

    /// The page uses the camera or microphone, or no more (followCall).
    public mutating func captures(_ id: UUID, _ on: Bool) -> Step {
        if on { capturing.insert(id) } else { capturing.remove(id) }
        switch PlayerCall.cardChange(capturing: on, hasCard: entry(id) != nil, madeByCall: callCards.contains(id)) {
        case .make:
            ending[id] = nil
            add(.init(id: id, playing: true))
            callCards.insert(id)
        case .remove: remove(id)
        case .none: break
        }
        guard !on else { return .read }
        callCards.remove(id)
        update(id) { $0.call = nil }
        return .nothing
    }

    /// What the page's media session takes, and the microphone and camera it set: "on", "off" or nothing.
    public mutating func controls(_ id: UUID, actions: [String], microphone: String?, camera: String?) {
        let call = PlayerCall.read(capturing: capturing.contains(id), actions: actions, microphone: microphone, camera: camera)
        update(id) {
            $0.hasPrevious = actions.contains("previoustrack")
            $0.hasNext = actions.contains("nexttrack")
            $0.call = call
        }
    }

    public mutating func update(_ id: UUID, _ change: (inout Entry) -> Void) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        change(&entries[i])
        settle()
    }

    /// Its video went out into the window, or came home.
    public mutating func pictureInPicture(_ id: UUID, _ on: Bool) {
        if on { pictureInPicture.insert(id) } else { pictureInPicture.remove(id) }
        awaiting.remove(id)
    }

    /// Its page is asked for its video as the tab is left (#1818): no card until it answers.
    public mutating func awaitsPicture(_ id: UUID, _ on: Bool) {
        if on { awaiting.insert(id) } else { awaiting.remove(id) }
    }

    /// Minimize on the video's window (#434): the tab has a card whatever its sound says.
    public mutating func minimized(_ id: UUID, playing: Bool) {
        if entry(id) != nil { update(id) { $0.hasVideo = true } } else { add(.init(id: id, playing: playing, hasVideo: true)) }
        if !onScreen.contains(id) { carded.insert(id) }
    }

    /// The ✕, or a page put to sleep: its card goes, and what its session said stays known.
    public mutating func remove(_ id: UUID) {
        ending[id] = nil
        callCards.remove(id)
        entries.removeAll { $0.id == id }
        settle()
    }

    /// A quiet page that goes elsewhere leaves the player; a playlist moving on keeps its card.
    public mutating func navigated(_ id: UUID, audible: Bool) {
        if !audible, entry(id) != nil { remove(id) }
    }

    /// The page is no more.
    public mutating func gone(_ id: UUID) {
        remove(id)
        sessions[id] = nil
        capturing.remove(id)
        pictureInPicture.remove(id)
        awaiting.remove(id)
    }

    private mutating func add(_ entry: Entry) {
        entries.append(entry)
        settle()
    }

    private mutating func settle() {
        carded = SidebarPlayerCards.carded(carded, listed: entries.map(\.id), playing: Set(entries.filter(\.playing).map(\.id)), onScreen: onScreen)
    }
}

/// The cards' colours as CSS (NowPlayingColors): Arc's palette rebuilt from the space's colour, or with "Player in the
/// space's colour" the sidebar's own under a selected tab's white.
public struct DesktopPlayerLook: Codable, Equatable, Sendable {
    public var dark: Bool
    public var fill, ink, title, hover, placeholder, filled, empty, knob: String

    public init(theme: SpaceTheme, systemDark: Bool, forcedDark: Bool? = nil, tint: NowPlayingTint = .arc, translucent: Bool = false) {
        let foot = DesktopPalette.foot(theme: theme, systemDark: systemDark, forcedDark: forcedDark, translucent: translucent)
        let hex = foot.theme.accent ?? foot.theme.colors.first
        let c = HexColor.components(hex ?? "").map { RGB($0.r, $0.g, $0.b) } ?? RGB(0.5, 0.5, 0.5)
        let (h, s, _) = SpaceTheme.hsb(c.r, c.g, c.b)
        let grey = s < 0.05
        func tone(_ s: Double, _ v: Double) -> RGB {
            let o = SpaceTheme.rgb(h: h, s: grey ? 0 : s, v: v)
            return RGB(o.0, o.1, o.2)
        }
        func over(_ alpha: Double) -> String { "rgb(\(foot.dark ? "255 255 255" : "0 0 0") / \(alpha))" }
        let shaded = SpaceTheme.shadedDark(hex)
        dark = foot.dark
        var ground = dark ? RGB.black.mixed(with: shaded, 0.15) : tone(0.012, 0.996)
        if tint == .theme {
            let f = NowPlayingTint.themeFill(ground: (foot.colour.r, foot.colour.g, foot.colour.b), dark: dark)
            ground = RGB(f.r, f.g, f.b)
        }
        fill = DesktopPalette.css(ground)
        ink = over(dark ? 0.66 : 0.5)
        title = over(dark ? 0.81 : 0.85)
        hover = over(dark ? 0.07 : 0.08)
        placeholder = over(dark ? 0.14 : 0.15)
        filled = DesktopPalette.css(dark ? tone(0.25, 0.99) : shaded)
        empty = over(dark ? 0.1 : 0.18)
        knob = DesktopPalette.css(dark ? RGB(0.86, 0.86, 0.85) : .white)
    }
}
