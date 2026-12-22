import Foundation

/// Settings ▸ Design ▸ App Icon on Windows and Linux (IconPane, AppIconManager). No system draws Icon Composer's layers here,
/// so what is offered is the icons that ship as pictures, and the person's own. The interface sends the one picked at each of
/// `sizes`; the launcher (Linux) and the shortcuts and windows (Windows) take them from files.
public enum DesktopAppIcon {
    public struct Choice: Encodable, Equatable, Sendable {
        public var id: String
        public var name: String
        /// What a screen reader says of its tile.
        public var label: String
        init(_ id: String, _ name: String) { (self.id, self.name, label) = (id, name, L10n.tr("\(name) app icon")) }
    }

    /// Cra's own here: Original without its ground, the one in the program.
    public static let standard = "plain"
    /// AppIconManager.customID.
    public static let own = "custom"
    /// AppIconManager's key.
    public static let key = "appIcon"

    public static let marks: [Choice] = [.init(standard, L10n.tr("No Background"))]
        + ["original", "segments", "midnight", "mono", "violet"].map { .init($0, AppIconComposition.name(of: $0) ?? $0) }
    /// AppIconManager.readyMade.
    public static let readyMade: [Choice] = [.init("candy", "Candy"), .init("hologram", "Hologram"), .init("neon", "Neon"), .init("fluted-glass", "Fluted Glass"), .init("schoolbook", "Schoolbook"),
                                             .init("colorful", "Colorful"), .init("canary", "Canary"), .init("early-birds", "Early Birds")]

    /// The pick as it is stored, `own` only while there is a picture for it.
    public static func current(_ stored: String?, hasOwn: Bool) -> String {
        guard let stored else { return standard }
        return (marks + readyMade).contains { $0.id == stored } || stored == own && hasOwn ? stored : standard
    }
    public static func name(of id: String) -> String { id == own ? L10n.tr("Your own icon") : (marks + readyMade).first { $0.id == id }?.name ?? "" }

    /// The sides asked of the interface: the desktops' and Windows' own.
    public static let sizes = [16, 24, 32, 48, 64, 128, 256]

    /// Those pictures as they came, in `sizes`' order; nil when one isn't a PNG of its size.
    public static func pictures(_ base64: [String]) -> [(size: Int, png: Data)]? {
        guard base64.count == sizes.count else { return nil }
        var out: [(size: Int, png: Data)] = []
        for (size, text) in zip(sizes, base64) {
            guard text.utf8.count <= 1 << 20, let png = Data(base64Encoded: text), side(of: png) == size else { return nil }
            out.append((size, png))
        }
        return out
    }

    /// A square PNG's side.
    static func side(of png: Data) -> Int? {
        let bytes = [UInt8](png.prefix(24))
        guard bytes.count == 24, bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) else { return nil }
        let number = { (at: Int) in bytes[at..<at + 4].reduce(0) { $0 << 8 | Int($1) } }
        return number(16) == number(20) ? number(16) : nil
    }

    /// Windows' icon file: each picture as a PNG, which it takes since Vista.
    public static func ico(_ pictures: [(size: Int, png: Data)]) -> Data {
        var head = Data(), body = Data()
        func put(_ value: Int, _ bytes: Int) { for n in 0..<bytes { head.append(UInt8(truncatingIfNeeded: value >> (8 * n))) } }
        put(0, 2); put(1, 2); put(pictures.count, 2)
        for (size, png) in pictures {
            // 256 is written 0. No palette, one plane, 32 bits.
            put(size % 256, 1); put(size % 256, 1); put(0, 2); put(1, 2); put(32, 2)
            put(png.count, 4); put(6 + 16 * pictures.count + body.count, 4)
            body += png
        }
        return head + body
    }

    /// Where a Linux desktop looks for cra.desktop's icon, in the person's own folder, which goes before the system's.
    public static func launcherFile(_ size: Int, data: String) -> String { "\(data)/icons/hicolor/\(size)x\(size)/apps/cra.png" }
}
