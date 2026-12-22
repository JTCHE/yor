import Testing
@testable import CraCore

struct DesktopScopeLookTests {
    private let tones = CommandBarTones(theme: SpaceTheme(colors: ["#7AA982"], intensity: 1, noise: 0, appearance: "dark"), dark: true)
    private func look(_ color: String?, site: Bool = true, fills: Bool = false) -> DesktopScopeLook { .init(siteColor: color, isSite: site, tones: tones, fills: fills, dark: true) }

    /// CommandBarView: the pill, the selected row and the field's selection take the site's colour.
    @Test func theSitesColour() {
        let red = look("#FF0000")
        #expect(red.pill == red.highlight && red.pill == ArcThemeData.Color(RGB(1, 0, 0)).css && red.fill == nil)
        let plain = look(nil)
        #expect(plain.highlight == nil && plain.pill == ArcThemeData.Color(tones.selection.rgb).css)
    }

    @Test func theBarIsFilledOnlyForASite() throws {
        let fill = try #require(ScopedSearchFill.fill(enabled: true, siteColor: "#FF0000", space: tones.selection.rgb, dark: true))
        #expect(look("#FF0000", fills: true).fill == ArcThemeData.Color(fill, 0.97).css)
        #expect(look("#000000", fills: true).fill == nil)
        #expect(look("#FF0000", site: false, fills: true) == look(nil, site: false))
    }
}
