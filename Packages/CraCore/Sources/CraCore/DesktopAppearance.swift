#if canImport(CoreGraphics)
import CoreGraphics
#else
import Foundation
#endif
import Foundation

/// Settings ▸ Design as the Windows and Linux interface draws it: what is not Arc's, over look.css (`DesktopLook`).
/// The rules are the Mac's own: TabSize, CornerRoundness, PageMargin, CardFill, SelectedTabLook, UnloadedTabFade.
public struct DesktopAppearance: Encodable, Equatable, Sendable {
    /// The open tab lit [SelectedTabLook], on a light space and on a dark one.
    public struct Glow: Encodable, Equatable, Sendable {
        public struct Look: Encodable, Equatable, Sendable {
            public var top: String, bottom: String, glow: String
            /// The shadow's blur in CSS, twice its σ, and how far down it falls.
            public var blur: Double, drop: Double
        }
        public var light: Look
        public var dark: Look

        init?(_ mode: SelectedTabGlow) {
            guard let light = SelectedTabLook.look(mode, dark: false), let dark = SelectedTabLook.look(mode, dark: true) else { return nil }
            func css(_ look: SelectedTabLook) -> Look {
                Look(top: look.hairlineTop.css, bottom: look.hairlineBottom.css, glow: look.glow.css, blur: 2 * look.glowRadius, drop: look.glowDrop)
            }
            (self.light, self.dark) = (css(light), css(dark))
        }
    }

    /// Variables of look.css that change, without their dashes, in points.
    public var css: [String: Double]?
    /// How far in the page is from the window's edges, and its corners.
    public var margin: Double
    public var corner: Double
    /// It fills the window: no shadow round it.
    public var fills: Bool?
    /// "Fit more in a narrow sidebar".
    public var narrow: Bool?
    public var glow: Glow?
    /// The open favorite's rim takes every colour of its logo.
    public var logoOutline: Bool?
    /// The sidebar is on the right.
    public var right: Bool?

    /// The window's own corners: Windows 11's (8 px); the frame of Linux's is rounder than the card or as round.
    public static let windowRadius: Double = 8
    /// Arc's round of the page's card (`contentCornerRadius` in look.css).
    public static let cardRadius: Double = 6

    /// Nil when all is Arc's. `fullScreen`: the window has the screen.
    public static func of(_ settings: AppSettings, fullScreen: Bool = false, sidebarShown: Bool = true) -> DesktopAppearance? {
        let it = DesktopAppearance(settings, fullScreen: fullScreen, sidebarShown: sidebarShown)
        return it == DesktopAppearance(AppSettings(), fullScreen: false, sidebarShown: true) ? nil : it
    }

    init(_ settings: AppSettings, fullScreen: Bool, sidebarShown: Bool) {
        let size = settings.tabSize, round = size.roundness, fills = CardFill.fillsWindow(edgeToEdge: settings.edgeToEdgeContent, fullScreen: fullScreen, sidebarShown: sidebarShown)
        margin = PageMargin.inset(margin: settings.pageMargin, fillsWindow: fills)
        let card = PageMargin.cardRadius(margin: settings.pageMargin, windowRadius: fullScreen ? 0 : Self.windowRadius, base: Self.cardRadius, roundness: round)
        corner = CardFill.cornerRadius(edgeToEdge: settings.edgeToEdgeContent, roundedCorners: settings.edgeToEdgeRoundedCorners, fullScreen: fullScreen, sidebarShown: sidebarShown, radius: card)
        self.fills = fills ? true : nil
        narrow = size.narrow ? true : nil
        glow = Glow(settings.selectedTabGlow)
        logoOutline = settings.favoriteLogoOutline ? true : nil
        right = settings.sidebarSide == .right ? true : nil
        let new = Self.variables(size, margin: margin, corner: corner), arc = Self.variables(.arc, margin: PageMargin.arc, corner: Self.cardRadius)
        let changed = new.filter { arc[$0.key] != $0.value }
        css = changed.isEmpty ? nil : changed
    }

    /// Those of look.css a setting reaches; `cardCorner` is a folder's card, less 4 a level [SidebarFolderCards].
    static func variables(_ size: TabSize, margin: Double, corner: Double) -> [String: Double] {
        let round = size.roundness
        return ["rowHeight": size.rowHeight, "tabFillCorner": size.tabFillCorner, "titleSize": size.textSize,
                "tileHeight": size.tileHeight, "tileCorner": size.tileCorner, "tileFavicon": size.tileFavicon,
                "spaceNameSize": size.spaceNameSize,
                "cardCorner": SidebarFolderCards.cornerRadius(level: 0, roundness: round), "cardInnerCorner": SidebarFolderCards.cornerRadius(level: 1, roundness: round),
                "cardDeepCorner": SidebarFolderCards.cornerRadius(level: 2, roundness: round),
                "fieldCorner": round.radius(arc: 12, side: CGFloat(TranslateURLLine.fieldHeight))].mapValues { Double($0) }
            .merging(["contentInset": margin, "contentCornerRadius": corner]) { $1 }
    }
}

/// How a loaded or unloaded row shows on Windows and Linux: whether its icon and title are faded [UnloadedTabFade].
public enum DesktopFade {
    public static let opacity = UnloadedTabFade.opacity

    public static func tab(_ settings: AppSettings, favorite: Bool, pinned: Bool, awake: Bool, open: Bool) -> Bool {
        favorite ? UnloadedTabFade.favoriteOpacity(fadeFavorites: settings.fadeUnloadedFavorites, awake: awake, selected: open) < 1
            : UnloadedTabFade.opacity(fadePinned: settings.fadeUnloadedPinnedTabs, fadeToday: settings.fadeUnloadedTodayTabs, pinned: pinned, awake: awake, selected: open) < 1
    }

    public static func folder(_ settings: AppSettings, pinned: Bool, tabs: [(awake: Bool, selected: Bool)]) -> Bool {
        UnloadedTabFade.folderOpacity(fadePinned: settings.fadeUnloadedPinnedTabs, fadeToday: settings.fadeUnloadedTodayTabs, pinned: pinned, tabs: tabs) < 1
    }

    /// A split's one name; its panes fade as tabs do (#2549).
    public static func split(_ settings: AppSettings, pinned: Bool, open: Bool, awake: [Bool]) -> Bool {
        UnloadedTabFade.splitOpacity(fadePinned: settings.fadeUnloadedPinnedTabs, fadeToday: settings.fadeUnloadedTodayTabs, pinned: pinned, selected: open, awake: awake).name < 1
    }

    /// Whether any row may be faded: what is loaded matters then.
    public static func isOn(_ settings: AppSettings) -> Bool { !UnloadedTabFadeChoice(settings).kinds.isEmpty }
}

extension UnloadedTabFadeChoice {
    /// The menu's items as Windows and Linux list them, and the choice in one word: "off" or "favorites,today".
    static var desktopOptions: [DesktopSettings.Option] {
        [.init(value: "off", title: L10n.tr("Off")), .init(value: Kind.favorites.rawValue, title: L10n.tr("Favorites"), rule: true),
         .init(value: Kind.pinned.rawValue, title: L10n.tr("Pinned tabs")), .init(value: Kind.today.rawValue, title: L10n.tr("Today tabs"))]
    }
    var desktopValue: String { kinds.isEmpty ? "off" : Kind.allCases.filter(kinds.contains).map(\.rawValue).joined(separator: ",") }

    init?(desktopValue value: String) {
        if value == "off" { self.init([]); return }
        let kinds = value.split(separator: ",").map { Kind(rawValue: String($0)) }
        guard !kinds.isEmpty, !kinds.contains(nil) else { return nil }
        self.init(Set(kinds.compactMap(\.self)))
    }
}
