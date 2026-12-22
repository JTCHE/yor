import Foundation

/// What Windows' and Linux's engine does to a page's picture for an agent (MCPPage.encode, which the Mac does with ImageIO).
public struct MCPPictureOrder: Codable, Equatable, Sendable {
    /// The part to keep, as fractions of the picture: x, y, width, height. None: all of it.
    public var crop: [Double]?
    /// In pixels; none: as many as the part has.
    public var width: Int?
    public var height: Int?
    public var png: Bool
    /// A JPEG's, of 100.
    public var quality: Int

    /// `crop` is in CSS pixels of `viewport`. Nil for a picture of no size.
    public init?(size: CGSize?, format: MCPScreenshot.Format, crop: CGRect?, viewport: CGSize?) {
        if let size {
            guard Int(size.width) > 0, Int(size.height) > 0 else { return nil }
            (width, height) = (Int(size.width), Int(size.height))
        }
        if let crop, let viewport, viewport.width > 0, viewport.height > 0 {
            let part = crop.intersection(CGRect(origin: .zero, size: viewport))
            guard !part.isNull, part.width > 0, part.height > 0 else { return nil }
            self.crop = [part.minX / viewport.width, part.minY / viewport.height, part.width / viewport.width, part.height / viewport.height].map { Double($0) }
        }
        png = format == .png
        quality = Int((MCPScreenshot.quality * 100).rounded())
    }
}
