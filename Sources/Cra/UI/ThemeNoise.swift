import AppKit

/// A fine tiled grain texture matching Arc's "grain" overlay: 96 pt at 2x (192x192 independent physical pixels)
/// with a seeded bell-shaped luminance distribution so Retina displays show crisp 1x1 matte grain instead of 2x2 blocks.
enum NoiseTexture {
    static let points = ThemeGrain.points

    static let image = picture(.grain)
    private static let sand = picture(.sand), denim = picture(.denim), tweed = picture(.tweed)

    /// The texture a theme's grain is drawn with (ThemeGrain, #1293).
    static func image(_ texture: ThemeOverlay) -> NSImage {
        switch texture {
        case .grain: return image
        case .sand: return sand
        case .denim: return denim
        case .tweed: return tweed
        }
    }

    /// What the theme editor's dial shows in its centre.
    static func knob(_ texture: ThemeOverlay) -> NSImage { image(texture) }

    static func knobScale(_ texture: ThemeOverlay) -> CGFloat { CGFloat(ThemeGrain.knobScale(texture)) }

    static func strength(_ texture: ThemeOverlay, isDark: Bool) -> Double { ThemeGrain.strength(texture, isDark: isDark) }

    static func compositingFilter(_ texture: ThemeOverlay, isDark: Bool) -> String {
        switch ThemeGrain.blend(texture, isDark: isDark) {
        case .multiply: return "multiplyBlendMode"
        case .screen: return "screenBlendMode"
        case .hardLight: return "hardLightBlendMode"
        }
    }

    /// ThemeGrain's tile as a picture of `points` pt at 2x.
    private static func picture(_ texture: ThemeOverlay) -> NSImage {
        let px = points * 2, grey = ThemeGrain.tile(texture)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: px * 4, bitsPerPixel: 32)!
        let data = rep.bitmapData!
        for (i, v) in grey.enumerated() {
            data[i * 4] = v; data[i * 4 + 1] = v; data[i * 4 + 2] = v; data[i * 4 + 3] = 255
        }
        rep.size = NSSize(width: points, height: points)
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        return img
    }
}

/// NoiseOverlay in AppKit: the noise texture tiled in points at 9–10%, multiplied over light themes,
/// screened over dark. The layer's background is the texture as a pattern, which Core Animation tiles:
/// a view that drew it in `draw(_:)` had a window-sized backing store, in half float on a wide-colour
/// display: the browser process's largest single allocation at one tab (16 Nov 2026).
final class ThemeNoiseView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor(patternImage: NoiseTexture.image).cgColor
    }

    required init?(coder: NSCoder) { fatalError() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    private var texture = ThemeOverlay.grain

    /// `texture` is the theme's (Arc's overlay, #1293); the strength keeps each about as strong at the same grain.
    func apply(noise: Double, isDark: Bool, texture: ThemeOverlay = .grain) {
        if texture != self.texture {
            self.texture = texture
            layer?.backgroundColor = NSColor(patternImage: NoiseTexture.image(texture)).cgColor
        }
        let opacity = noise * NoiseTexture.strength(texture, isDark: isDark)
        alphaValue = opacity
        setBlendActive(noise > 0 && ThemeOverlay.isVisible(opacity: opacity), isDark: isDark)
    }

    /// Hides the layer and clears its blend filter when inactive so WindowServer skips blending it.
    func setBlendActive(_ active: Bool, isDark: Bool) {
        let filter: String? = active ? NoiseTexture.compositingFilter(texture, isDark: isDark) : nil
        if isHidden == active { isHidden = !active }
        if (layer?.compositingFilter as? String) != filter {
            layer?.compositingFilter = filter
        }
    }

    /// cra://debug?themeTexture=: the texture drawn over the theme (#1293).
    var debugTexture: ThemeOverlay { texture }
}
