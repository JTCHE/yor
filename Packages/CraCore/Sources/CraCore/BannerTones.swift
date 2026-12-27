import Foundation

/// The tones of the cards above the sidebar's foot, an update's among them: the Mac's BannerPalette (UI/Updates/UpdateBanner.swift), measured on
/// Arc's purple space, for Windows and Linux.
public struct BannerTones: Codable, Equatable, Sendable {
    /// Its texts, its ✕, the stars around its title, its rows' symbols (and under the pointer) and their tiles, and the heart.
    public var title, secondary, tertiary, accent, icon, hoverIcon, heart, tile: String

    /// `ink`, `secondaryInk` and `tertiaryInk`: the sidebar's, which a dark space's card has.
    public init(theme: String, dark: Bool, ink: String, secondaryInk: String, tertiaryInk: String) {
        let c = HexColor.components(theme) ?? (0.55, 0.45, 0.75)
        let (h, s, measured) = SpaceTheme.hsb(c.r, c.g, c.b)
        func rgb(_ s: Double, _ v: Double) -> RGB {
            let o = SpaceTheme.rgb(h: h, s: max(0, min(1, s)), v: max(0, min(1, v)))
            return RGB(o.0, o.1, o.2)
        }
        func css(_ s: Double, _ v: Double, _ alpha: Double = 1) -> String {
            let solid = DesktopPalette.css(rgb(s, v))
            return alpha == 1 ? solid : solid.replacingOccurrences(of: ")", with: " / \(alpha))")
        }
        guard !dark else {
            (title, secondary, tertiary) = (ink, secondaryInk, tertiaryInk)
            accent = css(s * 0.55, 0.95)
            (icon, hoverIcon, heart, tile) = (accent, css(s * 0.4, 1), css(s * 0.5, 0.95, 0.45), "rgb(255 255 255 / 0.03)")
            return
        }
        // On a pale space the tones would vanish into the white card: their brightness stops where the symbols reach the purple space's
        // contrast (luminance 0.21, about 4:1 on white).
        func lin(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        func light(_ v: Double) -> Double { let o = rgb(s * 0.89, v * 0.913); return 0.2126 * lin(o.r) + 0.7152 * lin(o.g) + 0.0722 * lin(o.b) }
        var v = measured
        if light(v) > 0.21 {
            var lo = 0.0, hi = v
            for _ in 0..<20 { let m = (lo + hi) / 2; if light(m) > 0.21 { hi = m } else { lo = m } }
            v = lo
        }
        (title, secondary, tertiary) = (css(s * 1.2, 0.216), css(s * 1.2, 0.216, 0.7), css(s * 1.2, 0.216, 0.36))
        (accent, icon, hoverIcon) = (css(s * 0.9, min(1, max(v, 0.55) * 1.04)), css(s * 0.89, v * 0.913), css(s * 1.28, v * 0.78))
        (heart, tile) = (css(s * 0.735, v, 0.6), "rgb(0 0 0 / 0.015)")
    }
}
