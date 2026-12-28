import Foundation

/// A space's colours for the Windows and Linux sidebar, as CSS. The same rules as the Mac's palette (Theme.swift,
/// `fixedPalette`): the window has no blurred desktop behind it to let through, so a theme the Mac lays over its
/// material is drawn as the Mac draws it opaque, over that material's own grey (`SpaceBackground.opaquePreview`).
public struct DesktopPalette: Codable, Equatable, Sendable {
    public var dark: Bool
    /// The window's ground, as a CSS background: Arc's 45° gradient, a third colour over it from the top down.
    public var ground: String
    /// The same in a window that isn't in front [OpaqueThemeInactive]; nil for a theme that has `glass`, which has its own.
    public var resting: String?
    /// The same with the desktop showing through; nil for a theme the Mac draws opaque.
    public var glass: DesktopGlass?
    public struct Grain: Codable, Equatable, Sendable {
        public var texture: ThemeOverlay
        public var opacity: Double
        public var blend: ThemeGrain.Blend
    }
    /// The texture over the ground; nil when it wouldn't change a pixel.
    public var grain: Grain?
    /// Row titles.
    public var ink: String
    public var secondaryInk: String
    public var hover: String
    public var selected: String
    public var separator: String
    /// Favorite tiles and the address field.
    public var pill: String
    public var pillHover: String
    /// The page's address in the address field, and its "Search…".
    public var address: String
    public var placeholder: String
    /// The space's name over its rows.
    public var sectionTitle: String
    /// A message over the page (`ToastTones`): its colour before the white under it, the sheen on it and its words.
    public struct Toast: Codable, Equatable, Sendable {
        public var fill, top, bottom, ink: String
    }
    public var toast: Toast
    /// The + menu (`ArcMenuTones`), light or dark with the window and not the theme.
    public struct Menu: Codable, Equatable, Sendable {
        public var fill, hover, separator, shortcut, disabled, ink: String
    }
    public var menu: Menu
    /// The cards above its foot.
    public var banner: BannerTones
    /// "Clear" on the line above Today.
    public var clear: String
    /// A row's speaker and its ✕.
    public var rowGlyph: String
    public var rowClose: String
    /// A renamed split's count (`countBadgeFill`).
    public var badge: String
    /// The white over a card with no page (`PaneCardView.noTabVeil`).
    public var emptyCard: String
    /// Library ▸ Spaces' add button, and the icons of the page shown on its rail.
    public var addFill, addInk, railLines, railInside: String
    /// A folder's glyph: its outline, its front and its back.
    public var folderTint, folderFill, folderBack: String
    /// The empty Favorites card's badge and the star in it, and its edge under a drag (`Theme.toolbarColor`).
    public var cardInk, cardStar, cardEdge: String
    /// A help bubble in the space's colours, light or dark with the window and not the theme (`TooltipTones`): its edge, and
    /// its keys' caps with their glyphs and undersides.
    public var tipFill, tipEdge, tipTitle, tipCap, tipGlyph, tipCapEdge: String
    /// The sidebar over the page is dark, and has a line inside its edge.
    public var floatingDark: Bool

    /// `systemDark`: Windows' or the Linux desktop's own; `forcedDark`: View ▸ Appearance set to Light or Dark.
    /// `pageColor`: the front page's bar's, when "Sidebar follows the page" is on and it is known [PageTint].
    /// `translucent`: Settings ▸ "Translucent sidebar" [SidebarGlass].
    public init(theme: SpaceTheme, pageColor: String?, systemDark: Bool, forcedDark: Bool? = nil, incognito: Bool = false, translucent: Bool = false) {
        let tinted = PageTint.theme(space: theme, pageColor: pageColor, enabled: true), own = tinted != theme
        self.init(theme: tinted, systemDark: systemDark, forcedDark: PageTint.forcedDark(forcedDark, tinted: own), incognito: incognito, arcGround: PageTint.arcGround(tinted: own),
                  translucent: translucent, fades: own)
    }

    /// `fades`: a page's colour, opaque beside its bar and thinner below [PageTint.glassFade].
    public init(theme: SpaceTheme, systemDark: Bool, forcedDark: Bool? = nil, incognito: Bool = false, arcGround: Bool = true, translucent: Bool = false,
                fades: Bool = false) {
        let shownDark = forcedDark ?? systemDark
        let lightMaterial = theme.usesLightMaterial(systemDark: shownDark, forcedDark: forcedDark)
        let theme = theme.resolved(systemDark: shownDark)
        // Under the glass the space's Light or Dark picks the text, not its colours (#1144).
        let dark = translucent ? !lightMaterial : theme.isDark
        self.dark = dark
        floatingDark = SidebarBackdrop.floatingMaterialDark(paletteDark: dark, overMaterial: theme.solid || translucent, lightMaterial: lightMaterial)
        let tip = TooltipTones(theme: theme, darkAppearance: shownDark)
        (tipFill, tipEdge, tipTitle) = (Self.css(tip.fill), Self.css(tip.fill.mixed(with: .white, 0.1)), Self.css(tip.title))
        (tipCap, tipGlyph, tipCapEdge) = (Self.css(tip.badge), Self.css(tip.ink), Self.css(tip.badge.mixed(with: tip.ink, 0.5)))
        let arc = ArcMenuTones(theme: theme, dark: shownDark)
        menu = Menu(fill: Self.css(arc.fill), hover: Self.css(arc.hover), separator: Self.css(arc.separator), shortcut: Self.css(arc.shortcut), disabled: Self.css(arc.disabled), ink: Self.css(arc.ink))
        let told = ToastTones(colors: theme.colors), sheen = told.dark ? "0 0 0" : "255 255 255"
        toast = Toast(fill: Self.css(told.fill).replacingOccurrences(of: ")", with: " / \(ToastTones.fillOpacity))"),
                      top: "rgb(\(sheen) / \(told.sheenTop))", bottom: "rgb(\(sheen) / \(told.sheenBottom))", ink: Self.css(told.text))
        let shown = Ground(theme: theme, dark: dark, lightMaterial: lightMaterial, systemDark: systemDark, arcGround: arcGround, translucent: translucent)
        glass = shown.glass(theme, dark: dark, lightMaterial: lightMaterial, systemDark: systemDark, translucent: translucent, fades: fades)
        ground = translucent ? glass?.resting ?? shown.css : shown.css
        resting = glass == nil ? shown.resting(dark: dark, intensity: theme.intensity) : nil
        let texture = theme.texture, laid = theme.noise * ThemeGrain.strength(texture, isDark: dark)
        grain = theme.noise > 0 && ThemeOverlay.isVisible(opacity: laid)
            ? Grain(texture: texture, opacity: laid, blend: ThemeGrain.blend(texture, isDark: dark)) : nil
        // Pale glass over a black desktop is a mid-grey: the theme's own ink there needs to be darker to be read.
        ink = dark ? "rgb(255 255 255 / 0.92)" : Self.css(translucent ? theme.shadedDark.mixed(with: .black, 0.5) : theme.shadedDark)
        secondaryInk = dark ? "rgb(255 255 255 / 0.6)" : "rgb(0 0 0 / 0.5)"
        hover = dark ? "rgb(255 255 255 / 0.07)" : "rgb(0 0 0 / 0.045)"
        selected = dark ? "rgb(255 255 255 / 0.13)" : "rgb(255 255 255 / 0.74)"
        separator = dark ? "rgb(255 255 255 / 0.12)" : "rgb(0 0 0 / 0.09)"
        pill = Self.css(SidebarTones.pill(dark: dark))
        pillHover = Self.css(SidebarTones.pillHover(dark: dark))
        address = SidebarTones.address(dark: dark).map(Self.css) ?? ink
        placeholder = Self.css(SidebarTones.addressPlaceholder(dark: dark))
        sectionTitle = Self.css(SidebarTones.sectionTitle(dark: dark))
        clear = Self.css(SidebarTones.todayClear(dark: dark))
        rowGlyph = Self.css(SidebarTones.rowGlyph(dark: dark, close: false))
        rowClose = Self.css(SidebarTones.rowGlyph(dark: dark, close: true))
        let accent = theme.accent ?? theme.colors.first ?? "#DDDDDD"
        banner = BannerTones(theme: accent, dark: dark, ink: ink, secondaryInk: secondaryInk, tertiaryInk: "rgb(255 255 255 / 0.36)")
        badge = dark ? HexColor.components(accent).map { Self.css(.init($0.r, $0.g, $0.b)).replacingOccurrences(of: ")", with: " / 0.6)") } ?? "transparent"
            : Self.css(FolderTones(themeColor: accent, dark: false).front)
        // LibraryView.accent and its rail's icons.
        let folder = FolderTones(themeColor: accent, dark: false)
        addFill = dark ? "rgb(0 0 0)" : Self.css(folder.front)
        addInk = dark ? "rgb(255 255 255 / 0.94)" : Self.css(folder.outline)
        if dark {
            // White over the sidebar, opaque: the top colour over the material's grey.
            let under = translucent ? SidebarGlass.ground(dark: true) : theme.drawnOverMaterial && lightMaterial ? 0.75 : 0.2
            let top = RGB(under, under, under).mixed(with: shown.first, shown.firstAlpha)
            folderTint = Self.css(top.mixed(with: .white, 0.85))
            folderFill = Self.css(top.mixed(with: .white, 0.14))
            folderBack = folderFill
        } else {
            let wide = theme.extendedColors?.first.flatMap { $0.count >= 3 ? RGB($0[0], $0[1], $0[2]) : nil }
            let tones = wide.map { FolderTones(themeRGB: $0, dark: false) } ?? folder
            (folderTint, folderFill, folderBack) = (Self.css(tones.outline), Self.css(tones.front), Self.css(tones.back))
        }
        let bar = Self.toolbar(HexColor.components(accent).map { RGB($0.r, $0.g, $0.b) } ?? RGB(0.5, 0.5, 0.5), dark: dark)
        (cardInk, cardStar, cardEdge) = (dark ? ink : Self.css(bar), dark ? Self.css(bar) : folderFill, Self.css(bar))
        let rail = LibraryRailTile.iconColors(theme: theme, dark: dark)
        (railLines, railInside) = (Self.css(rail.lines), Self.css(rail.inside))
        let light = IncognitoLook.cardLight(theme.appearance, systemDark: systemDark, forcedDark: forcedDark, incognito: incognito)
        emptyCard = "rgb(255 255 255 / \(CardVeil.noTabCard(light: light, groundLightness: CardVeil.lightness(of: theme.colors))))"
    }

    /// The sidebar's colour at its foot, where the player's cards are (`playerGround`), and whether the space is dark.
    static func foot(theme: SpaceTheme, systemDark: Bool, forcedDark: Bool?, translucent: Bool = false) -> (colour: RGB, dark: Bool, theme: SpaceTheme) {
        let shown = forcedDark ?? systemDark, light = theme.usesLightMaterial(systemDark: shown, forcedDark: forcedDark)
        let theme = theme.resolved(systemDark: shown)
        let dark = translucent ? !light : theme.isDark
        let last = Ground(theme: theme, dark: dark, lightMaterial: light, systemDark: systemDark, translucent: translucent).base.last
        return (last.map { RGB($0.r, $0.g, $0.b) } ?? RGB(0.5, 0.5, 0.5), dark, theme)
    }

    /// The theme's first colour as the sidebar draws it (`gradientColors.first`), and whether the space is dark.
    static func head(theme: SpaceTheme, systemDark: Bool, forcedDark: Bool?, translucent: Bool = false) -> (colour: RGB, dark: Bool) {
        let shown = forcedDark ?? systemDark, light = theme.usesLightMaterial(systemDark: shown, forcedDark: forcedDark)
        let theme = theme.resolved(systemDark: shown), dark = translucent ? !light : theme.isDark
        return (Ground(theme: theme, dark: dark, lightMaterial: light, systemDark: systemDark, translucent: translucent).first, dark)
    }

    /// What the sidebar's rows lie on: whether the space is dark, and its colour at both ends of `stretch` of its gradient, in
    /// Display P3 numbers, which a coloured group's name reads against (GroupColor.title, #1268).
    public struct Under: Equatable, Sendable {
        public var dark: Bool
        public var grounds: [RGB]
        public func title(of colour: GroupColor) -> RGB? { colour.title(dark: dark, over: grounds) }
    }

    /// For the same theme and settings as `init(theme:pageColor:…)` draws (SpacePalette.grounds).
    public static func under(theme: SpaceTheme, pageColor: String? = nil, systemDark: Bool, forcedDark: Bool? = nil, translucent: Bool = false,
                             along stretch: ClosedRange<Double> = 0...1) -> Under {
        let tinted = PageTint.theme(space: theme, pageColor: pageColor, enabled: true), own = tinted != theme
        let forced = PageTint.forcedDark(forcedDark, tinted: own), shown = forced ?? systemDark
        let light = tinted.usesLightMaterial(systemDark: shown, forcedDark: forced), theme = tinted.resolved(systemDark: shown)
        let dark = translucent ? !light : theme.isDark
        let ground = Ground(theme: theme, dark: dark, lightMaterial: light, systemDark: systemDark, arcGround: PageTint.arcGround(tinted: own), translucent: translucent)
        return Under(dark: dark, grounds: SpaceGradient.grounds(ground.ends, overlay: ground.third, over: ground.grey, along: stretch,
                                                                fadingTo: translucent && own ? ground.firstAlpha : nil))
    }

    /// SpaceTheme.toolbarColor: less saturated on a dark theme, deep on a light one.
    static func toolbar(_ c: RGB, dark: Bool) -> RGB {
        let (h, s, v) = SpaceTheme.hsb(c.r, c.g, c.b)
        let o = SpaceTheme.rgb(h: h, s: dark ? s * 0.6 : min(1, s + 0.1), v: v * (dark ? 0.8 : 0.46))
        return RGB(o.0, o.1, o.2)
    }

    static func css(_ tone: SidebarTones.Tone) -> String { "rgb(\(tone.white ? "255 255 255" : "0 0 0") / \(tone.alpha))" }

    /// "#RRGGBB".
    public static func hex(_ c: RGB) -> String {
        "#" + [c.r, c.g, c.b].map { String(format: "%02X", Int((min(1, max(0, $0)) * 255).rounded())) }.joined()
    }

    public static func css(_ c: RGB) -> String {
        let byte = { (x: Double) in Int((min(1, max(0, x)) * 255).rounded()) }
        return "rgb(\(byte(c.r)) \(byte(c.g)) \(byte(c.b)))"
    }
}

/// `fixedPalette`'s gradient and overlay, sampled as the Mac samples them (`SpaceBackground.samples`).
private struct Ground {
    static let sampleCount = 9
    var base: [SpaceGradient.RGBA]
    /// The same colours before any grey is under them.
    var thin: [SpaceGradient.RGBA]
    var overlay: [SpaceGradient.RGBA]?
    /// The theme's first colour, and how much of it covers the material at the top.
    var first: RGB
    var firstAlpha: Double
    /// The gradient's two ends and its third colour, before any grey is under them, and that grey.
    var ends: [SpaceGradient.RGBA]
    var third: SpaceGradient.RGBA?
    var grey: Double

    init(theme: SpaceTheme, dark: Bool, lightMaterial: Bool, systemDark: Bool, arcGround: Bool = true, translucent: Bool = false) {
        let layers = SpaceGradient.layers(theme.colors.isEmpty ? ["#DDDDDD"] : theme.colors)
        let intensity = theme.intensity, see = theme.vibrant || theme.solid || translucent, over = theme.drawnOverMaterial
        let pull = see ? 0 : (1 - intensity) * (dark ? 0.35 : 0.6)
        let far = dark ? RGB.black : .white
        let read = { (hex: String) in HexColor.components(hex).map { RGB($0.r, $0.g, $0.b) } ?? RGB(0.5, 0.5, 0.5) }
        let tone = { (hex: String) -> RGB in
            let c = read(hex)
            guard !see, !dark else { return c.mixed(with: far, pull) }
            guard arcGround else { return c }
            let lit = { OpaqueThemeLight.channel($0, intensity: intensity) }
            return RGB(lit(c.r), lit(c.g), lit(c.b))
        }
        var stops = layers.base.map(tone), third = layers.overlay.map(tone)
        if see || (dark && pull == 0), let wide = theme.extendedColors, wide.count >= stops.count {
            let exact = wide.map { $0.count >= 3 ? RGB($0[0], $0[1], $0[2]) : nil }
            stops = stops.indices.map { exact[$0] ?? stops[$0] }
            if third != nil, exact.count > 2 { third = exact[2] ?? third }
        }
        if stops.count == 1 {
            stops.append(!see && !dark ? stops[0].mixed(with: .white, 0.15) : read(layers.base[0]).mixed(with: far, pull + 0.15))
        }
        let full = { (light: Double) in dark ? max(0.35, min(0.9, intensity * 2.2)) : min(0.95, intensity * light) }
        let top = translucent ? SidebarGlass.alpha(intensity: intensity) : over ? SpaceTheme.solidAlpha(intensity: intensity) : theme.vibrant ? full(1.70) : 1
        let bottom = over || translucent ? top : theme.vibrant ? full(2.35) : 1
        (first, firstAlpha) = (stops[0], top)

        // SpaceBackground.opaquePreview's grey under a see-through theme.
        if translucent {
            grey = SidebarGlass.ground(dark: dark)
        } else if lightMaterial || !dark {
            grey = 0.75
        } else if over {
            let shade: SidebarBackdrop = theme.drawnOverDarkGradientMaterial ? .solidActiveDarkGradient
                : systemDark && theme.solid && theme.lightTranslucency != true ? .solidActiveDarkOneColour : .solidActive
            grey = shade.liftTop + (1 - shade.liftTop) * (1 - shade.dim) * 0.18
        } else {
            grey = 0.287 + (1 - 0.287) * (1 - 0.804) * 0.18
        }
        let grey = grey
        ends = [(stops[0], top), (stops[stops.count - 1], bottom)].map { SpaceGradient.RGBA(r: $0.r, g: $0.g, b: $0.b, a: $1) }
        thin = SpaceGradient.samples(ends, count: Self.sampleCount)
        base = thin.map { c in
            let on = { (v: Double) in c.a * v + (1 - c.a) * grey }
            return .init(r: on(c.r), g: on(c.g), b: on(c.b))
        }
        self.third = third.map { .init(r: $0.r, g: $0.g, b: $0.b, a: 1) }
        overlay = third.map { c in
            (0..<Self.sampleCount).map { i in
                let t = Double(i) / Double(Self.sampleCount - 1)
                return .init(r: c.r, g: c.g, b: c.b, a: SpaceGradient.overlayLayerOpacity(at: t, baseOpacity: top + (bottom - top) * t))
            }
        }
    }

    /// CSS's 135° line runs from the window's top left at 45° in points, as Arc's axis does, to the far corner; Arc's
    /// last colour is `SpaceGradient.reach` of the way.
    var css: String { css(base) }

    /// Each colour as far lighter or darker as the Mac's in a window that isn't in front.
    func resting(dark: Bool, intensity: Double) -> String {
        let shift = OpaqueThemeInactive.shift(opaque: true, dark: dark, windowActive: false, intensity: intensity)
        return css(base.map { .init(r: OpaqueThemeInactive.apply($0.r, shift: shift), g: OpaqueThemeInactive.apply($0.g, shift: shift), b: OpaqueThemeInactive.apply($0.b, shift: shift)) })
    }

    func glass(_ theme: SpaceTheme, dark: Bool, lightMaterial: Bool, systemDark: Bool, translucent: Bool, fades: Bool) -> DesktopGlass? {
        guard translucent || theme.vibrant || theme.solid else { return nil }
        let share = translucent && dark ? DesktopGlass.clearDarkTint : 1
        let tint = thin.map { SpaceGradient.RGBA(r: $0.r, g: $0.g, b: $0.b, a: $0.a * share) }
        let layer = { (active: Bool) in
            translucent && dark && active ? DesktopGlass.clearDark(under: tint)
                : translucent ? SidebarGlass.backdrop(dark: dark, active: active, fullscreen: false, reduceTransparency: false, tintAvailable: false)
                : DesktopGlass.backdrop(theme, dark: dark, lightMaterial: lightMaterial, macOSDark: systemDark, active: active)
        }
        let clear = css(tint)
        let resting = translucent && fades ? faded : css(thin)
        let over = { (active: Bool, limit: Double) in "\(active ? clear : resting), \(DesktopGlass.css(layer(active), limit: limit))" }
        // What the colours let through already counts.
        let bare = max(0.01, 1 - (thin.map(\.a).min() ?? 1) * share)
        return DesktopGlass(blurred: over(true, 1), sharp: translucent ? over(true, min(1, DesktopGlass.sharpShare / bare)) : nil, resting: over(false, 1))
    }

    /// PageTint.glassFade, for one colour from the window's top down.
    private var faded: String {
        let c = DesktopPalette.css(first), end = PageTint.opaqueBand + PageTint.fadeLength
        return "linear-gradient(180deg, \(c) \(Int(PageTint.opaqueBand))px, \(c.dropLast()) / \((firstAlpha * 1000).rounded() / 1000)) \(Int(end))px)"
    }

    private func css(_ base: [SpaceGradient.RGBA]) -> String {
        let list = { (colours: [SpaceGradient.RGBA], reach: Double) in
            colours.enumerated().map { i, c in
                let place = (Double(i) / Double(colours.count - 1) * reach * 10000).rounded() / 100
                let alpha = c.a >= 1 ? "" : " / \((c.a * 1000).rounded() / 1000)"
                return DesktopPalette.css(RGB(c.r, c.g, c.b)).dropLast() + "\(alpha)) \(place)%"
            }.joined(separator: ", ")
        }
        let gradient = "linear-gradient(135deg, \(list(base, SpaceGradient.reach)))"
        return overlay.map { "linear-gradient(180deg, \(list($0, 1))), \(gradient)" } ?? gradient
    }
}
