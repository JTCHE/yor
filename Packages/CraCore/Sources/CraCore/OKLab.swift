import Foundation

/// Björn Ottosson's OKLab, for colours that keep the same perceived lightness across hues.
public enum OKLab {
    public static func from(r: Double, g: Double, b: Double) -> (L: Double, a: Double, b: Double) {
        func lin(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        let (lr, lg, lb) = (lin(r), lin(g), lin(b))
        let l = cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb)
        let m = cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb)
        let s = cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb)
        return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    /// Linear-light sRGB before clamping, so callers can tell whether it is in gamut.
    public static func toLinear(L: Double, a: Double, b: Double) -> (r: Double, g: Double, b: Double) {
        let l = pow(L + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m = pow(L - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s = pow(L - 0.0894841775 * a - 1.2914855480 * b, 3)
        return (4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
                -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
                -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    }

    public static func toRGB(L: Double, a: Double, b: Double) -> (r: Double, g: Double, b: Double) {
        func enc(_ c: Double) -> Double {
            let x = max(0, min(1, c))
            return x <= 0.0031308 ? x * 12.92 : 1.055 * pow(x, 1 / 2.4) - 0.055
        }
        let v = toLinear(L: L, a: a, b: b)
        return (enc(v.r), enc(v.g), enc(v.b))
    }

    /// The largest chroma at this lightness and hue that sRGB can show.
    public static func maxChroma(L: Double, hue: Double) -> Double {
        var lo = 0.0, hi = 0.4
        for _ in 0..<24 {
            let mid = (lo + hi) / 2
            let v = toLinear(L: L, a: mid * cos(hue), b: mid * sin(hue))
            if [v.r, v.g, v.b].allSatisfy({ $0 >= 0 && $0 <= 1 }) { lo = mid } else { hi = mid }
        }
        return lo
    }
}
