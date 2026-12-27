import Foundation
import Testing
@testable import CraCore

@Suite struct DesktopPaletteTests {
    private func theme(_ colors: [String], _ intensity: Double = 1, _ appearance: String = "light", solid: Bool = false) -> SpaceTheme {
        SpaceTheme(colors: colors, intensity: intensity, noise: 0, appearance: appearance, solid: solid)
    }

    private func ground(_ theme: SpaceTheme, systemDark: Bool = false, forcedDark: Bool? = nil) -> String {
        DesktopPalette(theme: theme, systemDark: systemDark, forcedDark: forcedDark).ground
    }

    @Test func darkThemesTakeWhiteTextAndLightOnesTheirOwnInk() {
        let dark = DesktopPalette(theme: theme(["#102030"], 1, "dark"), systemDark: false)
        #expect(dark.dark && dark.ink == "rgb(255 255 255 / 0.92)" && dark.ground.hasPrefix("linear-gradient(135deg, rgb(16 32 48) 0.0%"))
        let light = DesktopPalette(theme: theme(["#F8D558"]), systemDark: true)
        #expect(!light.dark && light.ink.hasPrefix("rgb(") && !light.ink.contains("255 255 255"))
    }

    /// Theme.swift's shown(windowActive:), as Arc's (GitHub #1401).
    @Test func anOpaqueThemeRestsInAWindowBehindOthers() throws {
        let dark = DesktopPalette(theme: theme(["#102030"], 1, "dark"), systemDark: false)
        #expect(try #require(dark.resting).hasPrefix("linear-gradient(135deg, rgb(0 5 21) 0.0%"))
        let light = DesktopPalette(theme: theme(["#808080"], 0), systemDark: false), first = { (css: String) in Int(css.components(separatedBy: "rgb(")[1].prefix { $0 != " " }) ?? 0 }
        #expect(first(try #require(light.resting)) == min(255, first(light.ground) + 29))
        // One that shows its material has the material's own rest.
        let see = DesktopPalette(theme: SpaceColorPresets.newSpaceTheme(index: 0), systemDark: false)
        #expect(see.resting == nil && see.glass != nil)
    }

    /// Theme.swift's toolbarColor, and which of the inks FavoritesEmptyCard gives its badge and its star.
    @Test func theEmptyFavoritesCardHasItsInks() {
        let light = DesktopPalette(theme: theme(["#808080"]), systemDark: false), dark = DesktopPalette(theme: theme(["#FF0000"], 1, "dark"), systemDark: false)
        #expect(light.cardInk == "rgb(59 53 53)" && light.cardEdge == light.cardInk && light.cardStar == light.folderFill)
        #expect(dark.cardInk == dark.ink && dark.cardStar == "rgb(204 82 82)" && dark.cardEdge == dark.cardStar)
    }

    /// ArcTooltip.swift: in the window's appearance, whatever the theme's is (GitHub #1100).
    @Test func helpBubblesFollowTheWindowNotTheTheme() {
        let day = DesktopPalette(theme: theme(["#F25E6B"]), systemDark: false), night = DesktopPalette(theme: theme(["#F25E6B"]), systemDark: true)
        let tones = TooltipTones(theme: theme(["#F25E6B"]), darkAppearance: true)
        #expect(night.tipFill == DesktopPalette.css(tones.fill) && night.tipTitle == DesktopPalette.css(tones.title) && night.tipGlyph == DesktopPalette.css(tones.ink))
        #expect(day.tipFill != night.tipFill && day.tipCap == night.tipCap)
        #expect(DesktopPalette(theme: theme(["#F25E6B"]), systemDark: false, forcedDark: true).tipFill == night.tipFill)
    }

    /// SpacePalette.grounds: what a coloured group's name is read against (GitHub #1268).
    @Test func aColouredGroupsNameReadsOnItsCardOverTheSpace() throws {
        func least(_ name: RGB, _ colour: GroupColor, _ under: DesktopPalette.Under) -> Double {
            let t = colour.tones(dark: under.dark)
            return under.grounds.map { GroupColor.contrast(name, $0.mixed(with: t.box, t.boxAlpha)) }.min() ?? 0
        }
        let teal = DesktopPalette.under(theme: theme(["#547C7B", "#547C7B"], 1, "dark"), systemDark: false), dias = try #require(GroupColor.purple.tones(dark: true).title)
        let name = try #require(teal.title(of: .purple))
        #expect(teal.dark && teal.grounds.count == 2 && least(dias, .purple, teal) < 1.4 && least(name, .purple, teal) >= 3)
        // Dia's own dark keeps Dia's name, and neutral has none.
        let night = DesktopPalette.under(theme: theme(["#1C1C1F", "#1C1C1F"], 1, "dark"), systemDark: false)
        #expect(night.title(of: .purple) == dias && night.title(of: .neutral) == nil)
        // Every kind of ground is the one the window draws there, whatever lets the desktop through.
        for theme in [theme(["#B4B4B4"]), theme(["#102030", "#547C7B"], 1, "dark"), theme(["#F8D558", "#F25E6B", "#6CBAD9"], 0.5), SpaceColorPresets.newSpaceTheme(index: 3)] {
            for system in [false, true] { for clear in [false, true] {
                let under = DesktopPalette.under(theme: theme, systemDark: system, translucent: clear)
                #expect(under.dark == DesktopPalette(theme: theme, systemDark: system, translucent: clear).dark)
                for colour in GroupColor.dias where colour != .neutral { #expect(least(try #require(under.title(of: colour)), colour, under) >= 3, "\(colour) \(theme.colors)") }
            } }
        }
        // The page's colour, when the sidebar follows it: the space's own is not what the name lies on.
        let followed = DesktopPalette.under(theme: theme(["#1C1C1F"], 1, "dark"), pageColor: "#FFFFFF", systemDark: false)
        #expect(!followed.dark && followed.grounds[0].r > 0.9)
        // And only the part of a gradient under the sidebar.
        let wide = theme(["#1C1C1F", "#547C7B"], 1, "dark")
        #expect(DesktopPalette.under(theme: wide, systemDark: false, along: 0...0.4).title(of: .purple) != DesktopPalette.under(theme: wide, systemDark: false).title(of: .purple))
    }

    /// ShinyToast.colors: the shown half's colours, whichever the window's appearance.
    @Test func aMessageOverThePageHasTheMacsColours() {
        for colors in [["#F8D558"], ["#102030", "#304050"]] {
            let tones = ToastTones(colors: colors), toast = DesktopPalette(theme: theme(colors), systemDark: false).toast
            #expect(toast.fill == DesktopPalette.css(tones.fill).dropLast() + " / 0.8)")
            #expect(toast.ink == (tones.dark ? "rgb(255 255 255)" : "rgb(0 0 0)"))
            #expect(toast.top == (tones.dark ? "rgb(0 0 0 / 0.2)" : "rgb(255 255 255 / 0.4)"))
            #expect(toast.bottom == (tones.dark ? "rgb(0 0 0 / 0.4)" : "rgb(255 255 255 / 0.2)"))
        }
    }

    /// SidebarView.creationMenuColors: in the window's appearance, whatever the theme's is (#822).
    @Test func thePlusMenuFollowsTheWindowNotTheTheme() {
        for dark in [false, true] {
            let tones = ArcMenuTones(theme: theme(["#F25E6B"]), dark: dark), menu = DesktopPalette(theme: theme(["#F25E6B"]), systemDark: dark).menu
            #expect([menu.fill, menu.hover, menu.separator, menu.shortcut, menu.disabled] == [tones.fill, tones.hover, tones.separator, tones.shortcut, tones.disabled].map(DesktopPalette.css))
            #expect(menu.ink == (dark ? "rgb(255 255 255)" : "rgb(0 0 0)"))
        }
    }

    @Test func anIncognitoWindowsEmptyCardIsNeverLight() {
        let light = theme(["#F8D558"])
        #expect(DesktopPalette(theme: light, systemDark: false, incognito: true).emptyCard
            == DesktopPalette(theme: theme(["#F8D558"], 1, "dark"), systemDark: false).emptyCard)
        #expect(DesktopPalette(theme: light, systemDark: false).emptyCard != DesktopPalette(theme: light, systemDark: false, incognito: true).emptyCard)
    }

    @Test func theGradientIsArcsAxisInNineOklabSteps() {
        let css = ground(theme(["#FF0000", "#0000FF"], 1, "dark"))
        #expect(css.hasPrefix("linear-gradient(135deg, rgb(255 0 0) 0.0%") && css.hasSuffix("rgb(0 0 255) 76.0%)"))
        #expect(css.components(separatedBy: "%").count == 10)
        // Halfway in Oklab, not the sRGB (128 0 128).
        let half = SpaceGradient.mix(.init(r: 1, g: 0, b: 0), .init(r: 0, g: 0, b: 1), 0.5)
        #expect(css.contains(DesktopPalette.css(RGB(half.r, half.g, half.b)) + " 38.0%"))
        #expect(ground(theme([])).contains("76.0%") && ground(theme(["#F8D558"])).contains("76.0%"))
    }

    @Test func aThirdColourIsAnOverlayFromTheTopDown() {
        let css = ground(theme(["#FF0000", "#0000FF", "#00FF00"], 1, "dark"))
        #expect(css.hasPrefix("linear-gradient(180deg, rgb(0 255 0 / 0.0) 0.0%"))
        #expect(css.contains("rgb(0 255 0 / 0.92) 100.0%), linear-gradient(135deg, rgb(255 0 0) 0.0%"))
    }

    @Test func anUnreadableColourIsGreyNotACrash() {
        #expect(ground(theme(["nope"], 1, "dark")).contains("rgb(128 128 128) 0.0%"))
    }

    @Test func aThemeTheMacDrawsSeeThroughIsMixedWithItsMaterial() {
        // 0.74 of the red over 75 % white.
        #expect(ground(theme(["#FF0000"], 1, "light", solid: true)).contains("rgb(238 50 50) 0.0%"))
    }

    @Test func viewAppearanceDecidesForEverySpace() {
        let auto = SpaceTheme.firstSpace
        #expect(ground(auto, systemDark: false, forcedDark: true) == ground(auto, systemDark: true))
        #expect(ground(auto, systemDark: true, forcedDark: false) == ground(auto, systemDark: false))
        #expect(ground(auto, systemDark: true) != ground(auto, systemDark: false))
    }

    @Test func grainIsLaidAsTheMacLaysIt() {
        var noisy = theme(["#102030"], 1, "dark")
        #expect(DesktopPalette(theme: noisy, systemDark: false).grain == nil)
        noisy.noise = 0.5
        #expect(DesktopPalette(theme: noisy, systemDark: false).grain == .init(texture: .grain, opacity: 0.031, blend: .hardLight))
        noisy.texture = .denim
        #expect(DesktopPalette(theme: noisy, systemDark: false).grain?.blend == .screen)
        noisy.appearance = "light"
        #expect(DesktopPalette(theme: noisy, systemDark: false).grain?.blend == .multiply)
    }
}
