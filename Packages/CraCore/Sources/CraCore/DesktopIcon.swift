import Foundation

public enum DesktopIcon {
    /// SpaceIconImage.isStoredPicture: a PNG no bigger than a few times the 96 px square a space's picture is kept in. It comes
    /// from sidebar.json, which another computer's sync or a hand edit can fill, so nothing else reaches a decoder.
    public static func isStoredPicture(_ data: Data) -> Bool {
        let head = [UInt8](data.prefix(24))
        guard head.count == 24, head.starts(with: [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), head[12..<16].elementsEqual("IHDR".utf8) else { return false }
        let side = { (at: Int) in head[at..<at + 4].reduce(0) { $0 << 8 | Int($1) } }
        return (1...384).contains(side(16)) && (1...384).contains(side(20))
    }
}

extension Space {
    /// The picture is drawn in the theme's ink, as a symbol is: Windows and Linux keep the switch that says so (Tint with theme),
    /// where the Mac sees it from the picture (SpaceIconTint).
    public var tintsIconImage: Bool { iconImage?.isEmpty == false && iconImageTinted == true }
}
