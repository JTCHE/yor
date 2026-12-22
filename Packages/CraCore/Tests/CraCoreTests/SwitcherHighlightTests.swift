import Foundation
import Testing
@testable import CraCore

@Suite struct SwitcherHighlightTests {
    @Test(arguments: ["#3366FF", "#E0457B", "#2FA36B"]) func keepsTheHueAtArcsLightness(accent: String) throws {
        let from = try #require(HexColor.components(accent)).self
        let hue = { (r: Double, g: Double, b: Double) in let lab = OKLab.from(r: r, g: g, b: b); return atan2(lab.b, lab.a) }
        for (dark, lightness) in [(true, 0.60), (false, 0.885)] {
            let fill = SwitcherHighlight(accent: accent, dark: dark)
            #expect(abs(OKLab.from(r: fill.color.r, g: fill.color.g, b: fill.color.b).L - lightness) < 0.01)
            #expect(abs(hue(fill.color.r, fill.color.g, fill.color.b) - hue(from.r, from.g, from.b)) < 0.05)
            #expect(fill.alpha == (dark ? 0.48 : 1))
        }
    }

    @Test func aGreyStaysGrey() {
        let fill = SwitcherHighlight(accent: "#808080", dark: false).color
        #expect(abs(fill.r - fill.g) < 0.01 && abs(fill.g - fill.b) < 0.01)
    }
}
