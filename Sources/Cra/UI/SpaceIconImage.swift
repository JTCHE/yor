import AppKit
import CraCore
import ImageIO
import UniformTypeIdentifiers

/// A picture the user chose as a space's icon (not in Arc). The file is read once, scaled down to
/// a 96 px square (about 7× the dock's 13 pt, so it stays sharp on a Retina screen and in the
/// Spaces page's larger tile) and kept as PNG bytes in `Space.iconImage`, so the icon travels
/// with sidebar.json and its sync and never depends on the original file again.
@MainActor
enum SpaceIconImage {
    static let pixels = 96
    /// What the open panel and the drop target take: PNG and SVG first, any other picture too.
    static let contentTypes: [UTType] = [.png, .svg, .jpeg, .heic, .image]

    private static let cache = NSCache<NSData, NSImage>()

    /// PNG bytes for the picture at `url`, fitted inside a transparent square, or nil when the file
    /// isn't a picture AppKit can read. An SVG is drawn at the target size, so it stays crisp.
    static func normalized(from url: URL) -> Data? {
        guard let source = NSImage(contentsOf: url), source.size.width > 0, source.size.height > 0 else { return nil }
        return normalized(source)
    }

    static func normalized(_ source: NSImage) -> Data? {
        let side = CGFloat(pixels)
        let scale = min(side / source.size.width, side / source.size.height)
        let w = (source.size.width * scale).rounded(), h = (source.size.height * scale).rounded()
        guard w >= 1, h >= 1,
              let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                         samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = NSSize(width: side, height: side)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        source.draw(in: NSRect(x: (side - w) / 2, y: (side - h) / 2, width: w, height: h),
                    from: .zero, operation: .sourceOver, fraction: 1)
        return rep.representation(using: .png, properties: [:])
    }

    /// The icon at `points` square: in full colour, or a template the caller tints (`template`).
    static func image(_ data: Data, points: CGFloat, template: Bool = false) -> NSImage? {
        let key = data as NSData
        let base: NSImage
        if let hit = cache.object(forKey: key) { base = hit } else {
            guard isStoredPicture(data), let made = NSImage(data: data) else { return nil }
            cache.setObject(made, forKey: key)
            base = made
        }
        guard let copy = base.copy() as? NSImage else { return nil }
        copy.size = NSSize(width: points, height: points)
        copy.isTemplate = template
        return copy
    }

    /// The icon at `points` square where its space isn't said to be open or closed (a menu, a header, a list): a picture of
    /// one colour is a template the caller tints, one of several has its colours (SpaceIconTint).
    static func picture(_ data: Data, points: CGFloat) -> NSImage? {
        image(data, points: points, template: isOneColour(data))
    }

    /// The icon at `points` square in two shades of `ink`, for the dock's closed spaces (SpaceIconTint.twoShades).
    static func twoShades(_ data: Data, points: CGFloat, ink: NSColor, dark: Bool) -> NSImage? {
        guard let bitmap = bitmap(data), let ink = ink.usingColorSpace(.sRGB) else { return nil }
        let byte = { (c: CGFloat) in UInt8((min(1, max(0, c)) * 255).rounded()) }
        let channels = (byte(ink.redComponent), byte(ink.greenComponent), byte(ink.blueComponent), byte(ink.alphaComponent))
        var shades = SpaceIconTint.twoShades(rgba: bitmap.rgba, ink: channels, dark: dark)
        return shades.withUnsafeMutableBytes { context($0, width: bitmap.width, height: bitmap.height)?.makeImage() }
            .map { NSImage(cgImage: $0, size: NSSize(width: points, height: points)) }
    }

    /// A space's new picture.
    static func setPicture(_ data: Data, space id: UUID, in store: SidebarStore) {
        guard var s = store.space(id) else { return }
        s.icon = .image(data)
        s.iconImageTinted = isOneColour(data) ? true : nil
        store.updateSpace(s)
    }

    private static let oneColour = NSCache<NSData, NSNumber>()

    /// Whether the stored picture is of one colour (SpaceIconTint). Remembered per picture, as the dock asks on every refresh.
    static func isOneColour(_ data: Data) -> Bool {
        let key = data as NSData
        if let hit = oneColour.object(forKey: key) { return hit.boolValue }
        let one = bitmap(data).map { SpaceIconTint.isOneColor(rgba: $0.rgba) } ?? false
        oneColour.setObject(NSNumber(value: one), forKey: key)
        return one
    }

    /// `image` in one colour, for a view that can't tint a template (a layer's contents).
    static func inked(_ image: NSImage, _ color: NSColor) -> NSImage {
        NSImage(size: image.size, flipped: false) { rect in
            image.draw(in: rect)
            color.set()
            rect.fill(using: .sourceAtop)
            return true
        }
    }

    /// The stored picture's pixels as SpaceIconTint reads them: 8-bit sRGB, premultiplied.
    private static func bitmap(_ data: Data) -> (rgba: [UInt8], width: Int, height: Int)? {
        guard isStoredPicture(data), let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let drawn = pixels.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = context(buf, width: w, height: h) else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return drawn ? (pixels, w, h) : nil
    }

    private static func context(_ pixels: UnsafeMutableRawBufferPointer, width: Int, height: Int) -> CGContext? {
        CGContext(data: pixels.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    /// Whether `data` is what `normalized` stores: a PNG no bigger than a few times its square. The
    /// bytes come from sidebar.json, which another Mac's sync or a hand edit can fill, so anything
    /// else (a PDF, an SVG, a huge bitmap) is never handed to a decoder.
    static func isStoredPicture(_ data: Data) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(source) as String? == UTType.png.identifier,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = props[kCGImagePropertyPixelWidth] as? Int, let h = props[kCGImagePropertyPixelHeight] as? Int
        else { return false }
        return w > 0 && h > 0 && w <= 4 * pixels && h <= 4 * pixels
    }

    /// A space's icon image: its picture, else its symbol (a template the caller tints). `points` is
    /// the symbol's size; a picture fills its square, so it is drawn a quarter larger, about what an
    /// emoji of that size covers.
    static func glyph(for space: Space, points: CGFloat, weight: NSFont.Weight = .medium) -> NSImage? {
        if let data = space.iconImage, !data.isEmpty {
            return picture(data, points: (points * 1.25).rounded())
        }
        return space.symbol.flatMap { SidebarSymbols.spaceImage($0, size: points, weight: weight) }
    }

    /// Choose Image…: a sheet-less open panel; `completion` gets the bytes, or nothing on cancel.
    static func choose(completion: @escaping (Data) -> Void) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = contentTypes
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = L10n.tr("Choose a PNG or SVG for this space's icon")
        panel.prompt = L10n.tr("Choose")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let data = normalized(from: url) { completion(data) } else { NSSound.beep() }
    }
}
