#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// The home page (RiseHomeView) on Windows and Linux: its colours, its places and its menu, for the interface to draw.
public enum DesktopHome {
    /// What a card with no page shows on Windows and Linux.
    public enum Fill: Equatable, Sendable {
        /// The home page: New tab opens ▸ Home Page.
        case page
        /// Its search alone, in the middle: a window with no tab and New tab opens ▸ Command Bar, where the Mac's card
        /// stays Arc's blank one (HomePage.shows). Asked for on Windows.
        case search
    }

    public static func fill(opens: NewTabOpens, panes: Int, noTab: Bool, emptyTab: Bool, inSplit: Bool) -> Fill? {
        if HomePage.shows(opens: opens, panes: panes, noTab: noTab, emptyTab: emptyTab, inSplit: inSplit) { return .page }
        return opens == .commandBar && noTab && panes == 0 ? .search : nil
    }

    /// HomePage.newTab, which types in the search that is already there rather than in a second one over it.
    public static func newTab(opens: NewTabOpens, fill: Fill?, forGroup: Bool, standalone: Bool) -> HomePage.NewTab {
        if fill == .search, !forGroup { return .barOnHome }
        return HomePage.newTab(opens: opens, homeShown: fill != nil, forGroup: forGroup, standalone: standalone)
    }

    /// The search alone: x, y, width, height, a little over the middle, where the eye lands (HomePageLayout.blockCentre).
    public static func searchAlone(width: Double, height: Double) -> [Double] {
        let bar = Frames(width: width, height: height, sites: 0).bar
        return [bar[0], max(8, (height * Double(HomePageLayout.blockCentre) - bar[3] / 2).rounded(.down)), bar[2], bar[3]]
    }

    /// How the page draws on its card (RiseHomeView.restyle, MainWindowController.syncHomePage), as CSS.
    public struct Look: Encodable, Equatable, Sendable {
        public var light: Bool
        /// Over the space's colours: the card's dark veil, or its white one.
        public var card: String
        /// The veil over a background's picture.
        public var veil: String?
        /// The mark's four segments, in `HomeMark.segments`' order.
        public var mark: [String]
        /// The space's colour, vivid: a scope's pill without a colour of its own.
        public var power: String
        /// The space's colour as text: See What's New.
        public var accent: String
        /// The space's colours, vivid, for the light the page comes in with: a dark or muted one would dim it (RiseHomeView.vivid).
        public var lights: [String]
    }

    /// - Parameters:
    ///   - colors: the theme's, as shown.
    ///   - onTab: the card is a New Tab's, not a window's with no tab.
    ///   - mean: the mean colour of the background's picture; nil without one.
    public static func look(colors: [String], appearanceLight: Bool, onTab: Bool, mean: RGB? = nil) -> Look {
        let dimmed = HomePage.dimsCard(newTabPage: true, onTab: onTab, appearanceLight: appearanceLight)
        let over = mean.map { HomeBackground.look(mean: ($0.r, $0.g, $0.b)) }
        let light = over?.light ?? HomePage.drawsLight(appearanceLight: appearanceLight, colors: colors, dimmed: dimmed)
        let ground = over?.ground ?? HomePage.ground(colors: colors, appearanceLight: appearanceLight, dimmed: dimmed)
        let first = colors.first.flatMap(HexColor.components).map { RGB($0.r, $0.g, $0.b) } ?? RGB(0.71, 0.33, 0.42)
        let power = HomeMark.vivid(red: first.r, green: first.g, blue: first.b)
        let vivid = rgb(hue: power.hue, saturation: power.saturation, brightness: power.brightness)
        let accent = HomePage.readableAccent((vivid.r, vivid.g, vivid.b), on: ground, light: light)
        let ink = Int((HomePage.dimmedCard.ink * 255).rounded())
        return Look(
            light: light,
            card: dimmed ? "rgb(\(ink) \(ink) \(ink) / \(round(HomePage.dimmedAlpha(colors: colors) * 100) / 100))"
                : "rgb(255 255 255 / \(CardVeil.noTabCard(light: appearanceLight, groundLightness: CardVeil.lightness(of: colors))))",
            veil: over.map { "rgb(\($0.veilWhite ? "255 255 255" : "0 0 0") / \($0.veilAlpha))" },
            mark: HomeMark.tones(hue: power.hue, saturation: power.saturation, brightness: power.brightness)
                .map { DesktopPalette.css(rgb(hue: $0.hue, saturation: $0.saturation, brightness: $0.brightness)) },
            power: DesktopPalette.css(vivid), accent: DesktopPalette.css(RGB(accent.r, accent.g, accent.b)),
            lights: colors.compactMap(HexColor.components).map {
                let c = HomeMark.vivid(red: $0.r, green: $0.g, blue: $0.b)
                return DesktopPalette.css(rgb(hue: c.hue, saturation: c.saturation, brightness: c.brightness))
            })
    }

    /// NSColor(hue:saturation:brightness:), each 0...1.
    static func rgb(hue: Double, saturation: Double, brightness: Double) -> RGB {
        let h = (hue - hue.rounded(.down)) * 6, c = brightness * saturation
        let x = c * (1 - abs(h.truncatingRemainder(dividingBy: 2) - 1)), m = brightness - c
        let (r, g, b): (Double, Double, Double) = switch Int(h) {
        case 0: (c, x, 0)
        case 1: (x, c, 0)
        case 2: (0, c, x)
        case 3: (0, x, c)
        case 4: (x, 0, c)
        default: (c, 0, x)
        }
        return RGB(r + m, g + m, b + m)
    }

    /// Where things go in a card, from its top left (RiseLayout).
    public struct Frames: Encodable, Equatable, Sendable {
        /// The search at rest: x, y, width, height.
        public var bar: [Double]
        /// The site cards that fit, left to right.
        public var sites: [[Double]]

        public init(width: Double, height: Double, sites count: Int) {
            func flat(_ r: CGRect) -> [Double] { [r.minX, r.minY, r.width, r.height].map { Double($0) } }
            bar = flat(RiseLayout.barFrame(cardWidth: width, cardHeight: height))
            sites = RiseLayout.siteFrames(cardWidth: width, cardHeight: height, count: count).map(flat)
        }
    }

    /// The part of a card the page draws in: x, width. All of it, but under a hidden sidebar that came out over the search:
    /// the search then goes beside it, if there is room for one. (Asked for on Linux; the Mac's sidebar covers it.)
    public static func room(width: Double, height: Double, covered: Double, onRight: Bool) -> (x: Double, width: Double) {
        let bar = Frames(width: width, height: height, sites: 0).bar, left = width - covered
        guard covered > 0, left >= leastRoom, onRight ? bar[0] + bar[2] > left - 8 : bar[0] < covered + 8 else { return (0, width) }
        return (onRight ? 0 : covered, left)
    }

    static let leastRoom = 260.0

    // MARK: The menu

    /// A row of the page's menu. `action` is what to ask the shell for; one with `under` opens a submenu.
    public struct Row: Encodable, Equatable, Sendable {
        public var action: String?
        public var title: String
        public var on: Bool?
        public var off: Bool?
        /// Under the row before it (NSMenuItem.indentationLevel).
        public var indent: Bool?
        public var under: [[Row]]?
        /// Beside its title.
        public var symbol: String?

        init(_ action: String?, _ title: String, symbol: String? = nil, on: Bool = false, off: Bool = false, indent: Bool = false, under: [[Row]]? = nil) {
            (self.action, self.title, self.symbol, self.under) = (action, title, symbol, under)
            (self.on, self.off, self.indent) = (on ? true : nil, off ? true : nil, indent ? true : nil)
        }
    }

    /// Backgrounds this desktop can show: its own picture only where that can be read (DesktopWallpaper).
    static func backgrounds(wallpaper: Bool) -> [HomeBackground.Kind] { HomeBackground.menuKinds.filter { $0 != .wallpaper || wallpaper } }

    /// RiseHomeView.pageMenu: a right-click on the page. `isPrivate`: an incognito or Blank Window.
    public static func menu(_ choices: HomePageChoices, row: HomeSpaceSites, ownSites: Bool, isPrivate: Bool) -> [Row] {
        HomeExtra.allCases.filter { !($0 == .sites && isPrivate) }.flatMap { extra -> [Row] in
            let own = Row("toggle.\(extra.rawValue)", extra.title, on: choices.shows(extra))
            guard extra == .sites else { return [own] }
            return [own, Row("addWebsite", L10n.tr("Add Website…"), off: row.pinned.count >= FrequentSites.limit, indent: true),
                    Row("ownSites", L10n.tr("Sites for This Space Only"), on: ownSites, indent: true)]
        }
    }

    /// RiseHomeView.cornerMenu's first rows, over the page's own: none in an incognito or Blank Window.
    public static func corner(_ background: HomeBackground?, isPrivate: Bool, wallpaper: Bool = false) -> [Row] {
        guard !isPrivate else { return [] }
        let ticked = background?.ticked ?? .none
        func row(_ kind: HomeBackground.Kind) -> Row { Row("background.\(kind.rawValue)", kind.title, on: kind == ticked) }
        let drawn = backgrounds(wallpaper: false).filter { $0 != .none }, own: [HomeBackground.Kind] = (wallpaper ? [.wallpaper] : []) + (background?.hasPicture == true ? [.picture] : [])
        // The Mac's own wallpaper has a line over it; without one, the person's picture goes on from the drawn ones.
        let groups = wallpaper ? [drawn, own] : [drawn + own]
        return [Row("editTheme", L10n.tr("Edit Theme…"), symbol: "paintbrush.pointed"),
                Row(nil, L10n.tr("Background"), symbol: "photo", under: [[row(.none)]] + groups.map { $0.map(row) } + [[Row("choosePicture", L10n.tr("Choose a Picture…"))]])]
    }

    /// What a press in that menu does.
    public enum Press: Equatable, Sendable {
        case toggle(HomeExtra), background(HomeBackground.Kind), addWebsite, ownSites, editTheme

        /// nil: nothing the menu has. Choose a Picture… is the interface's: only it can read the file.
        public init?(_ action: String) {
            let parts = action.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
            switch (parts[0], parts.count) {
            case ("toggle", 2):
                guard let extra = HomeExtra(rawValue: parts[1]) else { return nil }
                self = .toggle(extra)
            case ("background", 2):
                guard let kind = HomeBackground.Kind(rawValue: parts[1]) else { return nil }
                self = .background(kind)
            case ("addWebsite", 1): self = .addWebsite
            case ("ownSites", 1): self = .ownSites
            case ("editTheme", 1): self = .editTheme
            default: return nil
            }
        }
    }

    // MARK: The search

    /// The filled button (RiseHomeView.syncGo): the search engine's name while a search is picked, and whether it takes a press.
    public static func go(searchURL: String?, query: String, selected: Int) -> (title: String, enabled: Bool) {
        let host = searchURL.flatMap { URL(string: $0)?.host }
        return (host.map { FrequentSites.title(host: FrequentSites.hostKey("https://\($0)/") ?? $0, frontPageTitle: nil) } ?? L10n.tr("Go"),
                !query.trimmingCharacters(in: .whitespaces).isEmpty || selected > 0)
    }

    /// A shortcut's key caps, from its words: "Ctrl+Shift+T".
    public static func caps(_ display: String) -> [String] {
        guard display.count > 1 else { return display.isEmpty ? [] : [display] }
        // The last "+" may be the key itself.
        let plus = display.hasSuffix("+"), body = plus ? String(display.dropLast(2)) : display
        return body.split(separator: "+").map(String.init) + (plus ? ["+"] : [])
    }
}
