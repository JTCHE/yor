import Foundation

/// The tab switcher's selected card: Arc's semantic "hover" colour. In Arc's own data (JYSK and Victor spaces) the dark
/// one sits at OKLab lightness ≈ 0.60 in the theme's hue, close to the most saturated colour sRGB has there, at 48%
/// opacity; the light one is opaque at ≈ 0.885. A neutral Space uses a translucent white or black over the panel.
public struct SwitcherHighlight: Equatable, Sendable {
    public var color: RGB
    public var alpha: Double

    /// `accent`: the theme's accent source, as hex.
    public init(accent: String, dark: Bool) {
        let c = HexColor.components(accent) ?? (0.5, 0.5, 0.5)
        let lab = OKLab.from(r: c.r, g: c.g, b: c.b)
        let chroma = (lab.a * lab.a + lab.b * lab.b).squareRoot()
        if chroma < 0.001 {
            color = dark ? RGB(1, 1, 1) : RGB(0, 0, 0)
            alpha = dark ? 0.10 : 0.24
            return
        }
        let hue = atan2(lab.b, lab.a)
        let lightness = dark ? 0.60 : 0.885
        // Greys stay grey; anything with a clear hue gets Arc's near-full saturation.
        let target = OKLab.maxChroma(L: lightness, hue: hue) * (dark ? 0.87 : 0.5) * min(1, chroma / 0.03)
        let rgb = OKLab.toRGB(L: lightness, a: target * cos(hue), b: target * sin(hue))
        color = RGB(rgb.r, rgb.g, rgb.b)
        alpha = dark ? 0.48 : 1
    }

    /// Kept inside sRGB, whose edge the colour sits near.
    public var css: String {
        let byte = { (x: Double) in Int((min(1, max(0, x)) * 255).rounded()) }
        return "rgb(\(byte(color.r)) \(byte(color.g)) \(byte(color.b)) / \(alpha))"
    }
}
