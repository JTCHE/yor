import Foundation

/// A theme's grain, pixel by pixel: Cra's own textures, the same on the Mac, Windows and Linux. A tile is 96 pt at 2x
/// (192 × 192 pixels) with a seeded generator, so high-density screens show crisp 1 × 1 matte grain.
public enum ThemeGrain {
    public static let points = 96

    /// The tile of the texture a theme's grain is drawn with (Arc's overlay, #1293), greys from the top left. Not Arc's
    /// pictures: grain as it always was, sand coarser and lighter, denim a twill weave, tweed soft blotches.
    public static func tile(_ texture: ThemeOverlay) -> [UInt8] {
        switch texture {
        case .grain: grain
        case .sand: sand
        case .denim: denim
        case .tweed: tweed
        }
    }

    /// How strongly each texture is laid over the gradient at full grain. Dark grain uses hard-light at low opacity
    /// so texture stays consistent from near-black spaces through midtones without milky grey washout.
    public static func strength(_ texture: ThemeOverlay, isDark: Bool) -> Double {
        switch texture {
        case .grain: return isDark ? 0.062 : 0.09
        case .tweed: return isDark ? 0.1 : 0.09
        case .sand: return isDark ? 0.12 : 0.11
        case .denim: return isDark ? 0.14 : 0.13
        }
    }

    /// How it is laid over: CSS's names, and Core Animation's without their ending.
    public enum Blend: String, Codable, Sendable {
        case multiply
        case screen
        case hardLight = "hard-light"
    }

    public static func blend(_ texture: ThemeOverlay, isDark: Bool) -> Blend {
        guard isDark else { return .multiply }
        return texture == .grain ? .hardLight : .screen
    }

    /// How much bigger than in the sidebar the dial's 41 pt centre draws a texture, so each reads there as Arc's knob
    /// pictures do: grain as it always was, sand's specks and denim's weave magnified.
    public static func knobScale(_ texture: ThemeOverlay) -> Double {
        switch texture {
        case .grain: return 0.5
        case .sand, .tweed: return 1
        case .denim: return 2
        }
    }

    /// A seeded generator, so a texture is the same at every launch.
    private struct SplitMix: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    /// Each pixel's grey from `grey(x, y)` (0...1, pixels from the top left).
    private static func tile(_ grey: (Int, Int) -> Double) -> [UInt8] {
        let px = points * 2
        var data = [UInt8](repeating: 0, count: px * px)
        for y in 0..<px {
            for x in 0..<px { data[y * px + x] = UInt8(max(0, min(255, (grey(x, y) * 255).rounded()))) }
        }
        return data
    }

    static let grain: [UInt8] = {
        let px = points * 2
        var rng = SplitMix(state: 1293_0)
        var raw = [Double](repeating: 0, count: px * px)
        for i in 0..<(px * px) {
            raw[i] = (Double.random(in: 0...1, using: &rng) + Double.random(in: 0...1, using: &rng)) * 0.5
        }
        // Gentle 10% neighbor correlation matches photographic film grain without creating 2x2 blocks.
        return tile { x, y in
            let c = raw[y * px + x]
            let n = raw[y * px + (x + 1) % px] + raw[y * px + (x + px - 1) % px]
                  + raw[((y + 1) % px) * px + x] + raw[((y + px - 1) % px) * px + x]
            return 0.86 * c + 0.035 * n
        }
    }()

    /// Fine specks, mostly pale with darker ones among them and a few clumped together: coarser and lighter than
    /// grain, and with more contrast.
    static let sand: [UInt8] = {
        let points = 96, px = points * 2
        var rng = SplitMix(state: 1293_1)
        func speck() -> Double {
            Double.random(in: 0...1, using: &rng) < 0.68 ? Double.random(in: 0.78...1, using: &rng) : Double.random(in: 0.25...0.6, using: &rng)
        }
        // One speck a point (2 × 2 pixels), then clumps of two or three points here and there.
        var field = [Double](repeating: 0, count: px * px)
        for y in stride(from: 0, to: px, by: 2) {
            for x in stride(from: 0, to: px, by: 2) {
                let v = speck()
                for d in [(0, 0), (1, 0), (0, 1), (1, 1)] { field[(y + d.1) * px + x + d.0] = v }
            }
        }
        for _ in 0..<(px * px / 40) {
            let cx = Int.random(in: 0..<px, using: &rng), cy = Int.random(in: 0..<px, using: &rng), v = speck()
            for dy in 0..<3 { for dx in 0..<3 { field[((cy + dy) % px) * px + (cx + dx) % px] = v } }
        }
        return tile { field[$1 * px + $0] }
    }()

    /// A 2/1 twill, light: threads rising to the right every 3 pt, a little unevenness along them and a fine grain
    /// over it. The period divides the tile, so it repeats without a seam.
    static let denim: [UInt8] = {
        let points = 96, px = points * 2, period = 6
        var rng = SplitMix(state: 1293_2)
        let threads = (0..<px).map { _ in Double.random(in: -0.02...0.02, using: &rng) }
        let fine = (0..<(px * px)).map { _ in Double.random(in: -0.05...0.05, using: &rng) }
        return tile { x, y in
            let d = ((x - y) % period + period) % period
            let twill = d < 4 ? 0.9 : 0.74
            return twill + threads[(x + y) % px] + fine[y * px + x]
        }
    }()

    /// Soft blotches a few points across: two coarse random grids, smoothed and added, with fine grain over them.
    static let tweed: [UInt8] = {
        let points = 96, px = points * 2
        var rng = SplitMix(state: 1293_3)
        func layer(_ cells: Int) -> (Int, Int) -> Double {
            let grid = (0..<(cells * cells)).map { _ in Double.random(in: -1...1, using: &rng) }
            let step = Double(px) / Double(cells)
            func g(_ i: Int, _ j: Int) -> Double { grid[(j % cells) * cells + i % cells] }
            return { x, y in
                let fx = Double(x) / step, fy = Double(y) / step
                let i = Int(fx), j = Int(fy)
                let tx = fx - Double(i), ty = fy - Double(j)
                let sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty)
                let top = g(i, j) + (g(i + 1, j) - g(i, j)) * sx
                let bottom = g(i, j + 1) + (g(i + 1, j + 1) - g(i, j + 1)) * sx
                return top + (bottom - top) * sy
            }
        }
        let broad = layer(12), small = layer(48)
        let fine = (0..<(px * px)).map { _ in Double.random(in: -0.05...0.05, using: &rng) }
        return tile { x, y in 0.76 + 0.07 * broad(x, y) + 0.06 * small(x, y) + fine[y * px + x] }
    }()
}
