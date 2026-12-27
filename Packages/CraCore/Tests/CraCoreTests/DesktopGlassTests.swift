import CraCore
import Foundation
import Testing

/// The window with the desktop showing through it, on Windows and Linux (Ideas #366).
@Suite struct DesktopGlassTests {
    private func theme(_ colours: [String], _ intensity: Double = 0.5, _ look: String = "light") -> SpaceTheme {
        SpaceTheme(colors: colours, intensity: intensity, noise: 0, appearance: look)
    }

    /// "linear-gradient(…)" lists as this draws them, over `behind`: the grey or colour at the top and at the bottom.
    private func drawn(_ css: String, over behind: Double) throws -> [[Double]] {
        let layers = css.components(separatedBy: "linear-gradient(").dropFirst()
        return try [true, false].map { top in
            var on = [behind, behind, behind].map { $0 * 255 }
            for layer in layers.reversed() {
                let stops = layer.components(separatedBy: "rgb(").dropFirst().map { $0.components(separatedBy: ")")[0] }
                let stop = try #require(top ? stops.first : stops.last).components(separatedBy: " / ")
                let alpha = stop.count > 1 ? try #require(Double(stop[1])) : 1
                let colour = stop[0].split(separator: " ").compactMap { Double($0) }
                try #require(colour.count == 3)
                on = zip(colour, on).map { $0 * alpha + $1 * (1 - alpha) }
            }
            return on
        }
    }

    private func luminance(_ c: [Double]) -> Double {
        let l = c.map { v in v / 255 <= 0.04045 ? v / 255 / 12.92 : pow((v / 255 + 0.055) / 1.055, 2.4) }
        return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
    }

    /// The contrast of the row titles with `ground`.
    private func contrast(_ palette: DesktopPalette, on ground: [Double]) throws -> Double {
        let parts = palette.ink.dropFirst(4).dropLast().components(separatedBy: " / "), alpha = parts.count > 1 ? try #require(Double(parts[1])) : 1
        let ink = parts[0].split(separator: " ").compactMap { Double($0) }
        let a = luminance(zip(ink, ground).map { $0 * alpha + $1 * (1 - alpha) }), b = luminance(ground)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    @Test func onlyWhatTheMacDrawsSeeThroughIs() {
        #expect(!AppSettings().translucentSidebar)
        for preset in SpaceTheme.presets { #expect(DesktopPalette(theme: preset, systemDark: false).glass == nil) }
        var solid = theme(["#F25E6B"])
        solid.solid = true
        #expect(DesktopPalette(theme: solid, systemDark: false).glass?.sharp == nil)
        #expect(DesktopPalette(theme: solid, systemDark: false).glass != nil)
        let glass = DesktopPalette(theme: SpaceTheme.presets[0], systemDark: false, translucent: true)
        #expect(glass.glass?.sharp != nil && glass.ground == glass.glass?.resting)
        #expect(!glass.ground.contains("/ 0.0"))
    }

    /// Arc's one colour over its dark material: α · colour + (1 − α)(66 + 0.52 · behind), and grey 212 at rest (SidebarBackdropTests).
    @Test func aOneColourThemeReadsAsOnTheMac() throws {
        var solid = theme(["#26456B"], 0.8, "dark")
        solid.solid = true
        let glass = try #require(DesktopPalette(theme: solid, systemDark: false).glass)
        let alpha = SpaceTheme.solidAlpha(intensity: 0.8)
        for behind in [0.0, 1] {
            let red = try drawn(glass.blurred, over: behind)[0][0]
            #expect(abs(red - (alpha * 0x26 + (1 - alpha) * (66.3 + 0.518 * 255 * behind))) < 2)
        }
        let rest = try drawn(glass.resting, over: 0)[0][0]
        #expect(abs(rest - (alpha * 0x26 + (1 - alpha) * 212)) < 2)
        #expect(try drawn(glass.resting, over: 1)[0][0] == rest)
    }

    /// Every preset, on Light and on Dark, over a black and over a white desktop: row titles stay readable.
    @Test func titlesAreReadableOverAnyDesktop() throws {
        for preset in SpaceTheme.presets + [.firstSpace, .incognito] {
            for dark in [false, true] {
                let palette = DesktopPalette(theme: preset, systemDark: dark, translucent: true), glass = try #require(palette.glass)
                for css in [glass.blurred, try #require(glass.sharp), glass.resting] {
                    for behind in [0.0, 1] {
                        for ground in try drawn(css, over: behind) { #expect(try contrast(palette, on: ground) >= 4.5, "\(preset.colors) \(dark) over \(behind): \(css)") }
                    }
                }
            }
        }
    }

    @Test func aSharpDesktopHardlyShows() throws {
        for preset in SpaceTheme.presets {
            let glass = try #require(DesktopPalette(theme: preset, systemDark: true, translucent: true).glass)
            let through = { (css: String) in zip(try drawn(css, over: 1)[0], try drawn(css, over: 0)[0]).map { ($0 - $1) / 255 }.max() ?? 1 }
            #expect(try through(try #require(glass.sharp)) <= DesktopGlass.sharpShare + 0.01)
            #expect(try through(glass.blurred) > 0.15)
            #expect(try through(glass.resting) == 0)
        }
    }

    /// A near-black theme lets a third of the desktop through, from the window's very top, with a page's colour too.
    @Test func aNearBlackThemeIsSeeThroughToTheTop() throws {
        for page in [nil, "#0D1117"] {
            let glass = try #require(DesktopPalette(theme: theme(["#181818", "#262626"], 0.9, "dark"), pageColor: page, systemDark: true, translucent: true).glass)
            for (light, black) in zip(try drawn(glass.blurred, over: 1), try drawn(glass.blurred, over: 0)) { #expect((light[0] - black[0]) / 255 > 0.3) }
            #expect(try drawn(glass.resting, over: 1) == drawn(glass.resting, over: 0))
        }
    }

    /// The space's Light or Dark picks the text under the glass, not its colours (#1144).
    @Test func theSpacesLookPicksTheText() {
        let pale = theme(["#F4F1EA"], 0.6, "dark"), deep = theme(["#101820"], 0.6, "light")
        #expect(DesktopPalette(theme: pale, systemDark: false, translucent: true).dark)
        #expect(!DesktopPalette(theme: deep, systemDark: true, translucent: true).dark)
    }
}
