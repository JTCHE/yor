import Foundation

/// The colours of Arc's developer bar for a space's theme (GitHub #42), as `SpaceTheme.developerBarColor` and its
/// neighbours (TabSwitcherView.swift) compute them on the Mac.
public struct DeveloperBarTones: Equatable, Sendable {
    public var fill, divider, selection: ArcThemeData.Color

    /// `accent`: `SpaceTheme.accentSource`.
    public init(accent: String) {
        let c = HexColor.components(accent) ?? (0.5, 0.5, 0.5), black = c == (0, 0, 0)
        let lab = OKLab.from(r: c.r, g: c.g, b: c.b)
        let hue = atan2(lab.b, lab.a), share = min(1, (lab.a * lab.a + lab.b * lab.b).squareRoot() / 0.03)
        func tone(_ L: Double, _ k: Double, _ alpha: Double) -> ArcThemeData.Color {
            let chroma = OKLab.maxChroma(L: L, hue: hue) * share
            let rgb = OKLab.toRGB(L: L, a: chroma * cos(hue), b: chroma * sin(hue))
            return .init(RGB(rgb.r * k, rgb.g * k, rgb.b * k), alpha)
        }
        fill = tone(black ? 0.316 : 0.552, 0.8075, 1)
        divider = black ? .init(RGB(0.33, 0.33, 0.33), 0.75) : tone(0.68, 1, 0.45)
        selection = tone(0.68, 1, 0.6)
    }
}

extension DeveloperBarAddress.Glyph: Codable {}

extension DesktopPaneBar {
    /// What a bar over a page of a Developer Mode site has besides an ordinary one's.
    public struct Developer: Codable, Equatable, Sendable {
        /// What it reads: the whole address, or what was typed over it.
        public var address: String
        public var typed: Bool?
        public var glyph: DeveloperBarAddress.Glyph
        public var divider, selection: String

        public init(url: String, draft: String? = nil, tones: DeveloperBarTones) {
            address = draft ?? DeveloperBarAddress.displayURL(url)
            typed = draft == nil ? nil : true
            glyph = DeveloperBarAddress.glyph(url: url)
            divider = tones.divider.css
            selection = tones.selection.css
        }
    }

    /// Its height, as the interface draws it.
    public static func height(developer: Bool) -> Double { developer ? PaneBar.developerHeight : PaneBar.height }

    /// Arc's developer bar over the page at `url`. `offers`: whether this computer has a command, so that a button that would
    /// do nothing isn't there.
    public init(developer url: String, draft: String? = nil, accent: String, inSplit: Bool, sidebarVisible: Bool, focused: Bool, pinned: [String] = [],
                reader: ToolbarComposition.ReaderButton = .none, offers: (String) -> Bool) {
        func composition(hovered: Bool) -> ToolbarComposition {
            ToolbarComposition(kind: .developer, inSplit: inSplit, sidebarVisible: sidebarVisible, focusedPane: focused, hovered: hovered,
                               canGoBack: false, canGoForward: false, isLoading: false, pinnedExtensions: pinned, reader: reader)
        }
        self.init(empty: true, inSplit: inSplit, sidebarVisible: sidebarVisible, focused: focused)
        let rest = composition(hovered: false), all = composition(hovered: true)
        let window = offers("capturePortrait"), area = offers("capturePage")
        let has = { (item: ToolbarComposition.Item) in
            switch item {
            case .captureWindow: window
            case .capture: area
            case .secondDivider: window || area
            default: true
            }
        }
        let items = { (full: [ToolbarComposition.Item], shown: [ToolbarComposition.Item]) in
            full.filter(has).map { Item(developer: $0, onHover: !shown.contains($0)) }
        }
        left = items(all.left, rest.left)
        right = items(all.right, rest.right)
        let tones = DeveloperBarTones(accent: accent)
        developer = Developer(url: url, draft: draft, tones: tones)
        fill = tones.fill.css
        ink = "rgb(255 255 255 / 0.8)"
        // White, 7 % of the way to the fill.
        let c = tones.fill.rgb, towards = { (v: Double) in 1 - 0.07 * (1 - v) }
        dim = ArcThemeData.Color(RGB(towards(c.r), towards(c.g), towards(c.b))).css
        hover = "rgb(255 255 255 / 0.08)"
        rule = "rgb(255 255 255 / 0.1)"
    }
}

extension DesktopPaneBar.Item {
    init(developer item: ToolbarComposition.Item, onHover: Bool) {
        self.init(item, onHover: onHover)
        switch item {
        case .copyURL: kind = "copyURL"
        case .divider, .secondDivider: kind = "divider"
        case .captureWindow: kind = "capturePortrait"
        case .capture: kind = "capturePage"
        case .console: kind = "jsConsole"
        case .network: kind = "networkPanel"
        case .inspect: kind = "inspectElement"
        case .extensions: kind = "extensions"
        default: break
        }
    }
}
