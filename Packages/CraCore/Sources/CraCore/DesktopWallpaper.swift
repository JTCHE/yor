import Foundation

/// The desktop's own picture, for the home page's Background ▸ Desktop Wallpaper on Windows and Linux: where each desktop keeps
/// what it shows. Nil where it shows none, or says nothing of it (a compositor whose picture another program draws).
public enum DesktopWallpaper {
    /// What the interface can draw, by the end of its name.
    public static let kinds: Set<String> = ["jpg", "jpeg", "png", "webp", "avif", "bmp", "gif"]
    /// Bigger files are left out: the whole picture goes to the interface.
    public static let limit = 32 << 20

    /// Windows' own copy of the picture, a JPEG or PNG whatever it was made from.
    public static func windows(appData: String) -> String { appData + #"\Microsoft\Windows\Themes\TranscodedWallpaper"# }

    public enum Source: Equatable, Sendable { case plasma, settings(schema: String, dark: String?), xfce }
    /// Who keeps it, by XDG_CURRENT_DESKTOP.
    public static func source(desktop: String) -> Source? {
        for name in desktop.lowercased().split(separator: ":") {
            switch name {
            case "kde": return .plasma
            case "gnome", "unity", "budgie", "pantheon": return .settings(schema: "org.gnome.desktop.background", dark: "picture-uri-dark")
            case "x-cinnamon", "cinnamon": return .settings(schema: "org.cinnamon.desktop.background", dark: nil)
            case "xfce": return .xfce
            default: continue
            }
        }
        return nil
    }

    /// A file's path in "file:///…", or as it is; `'…'` around it is gsettings'.
    public static func path(_ text: String) -> String? {
        var text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count > 1, text.hasPrefix("'"), text.hasSuffix("'") { text = String(text.dropFirst().dropLast()) }
        if text.hasPrefix("file://") { text = String(text.dropFirst(7)).removingPercentEncoding ?? "" }
        return text.hasPrefix("/") ? text : nil
    }

    /// Plasma's `plasma-org.kde.plasma.desktop-appletsrc`: the image of its first desktop that has one. It may be a folder of sizes.
    public static func plasma(_ config: String) -> String? {
        var group = ""
        for line in config.split(whereSeparator: \.isNewline).map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if line.hasPrefix("[") { group = line } else if group.hasPrefix("[Containments]"), group.hasSuffix("[Wallpaper][org.kde.image][General]"), line.hasPrefix("Image=") {
                if let found = path(String(line.dropFirst(6))) { return found }
            }
        }
        return nil
    }

    /// In such a folder (`contents/images/1920x1080.png`), the smallest as big as `width` × `height`, else the biggest.
    public static func best(of names: [String], width: Int, height: Int) -> String? {
        let sized = names.compactMap { name -> (name: String, w: Int, h: Int)? in
            let parts = name.split(separator: "."), size = parts.first?.split(separator: "x").compactMap { Int($0) } ?? []
            return parts.count == 2 && size.count == 2 && kinds.contains(parts[1].lowercased()) ? (name, size[0], size[1]) : nil
        }.sorted { $0.w * $0.h < $1.w * $1.h }
        return (sized.first { $0.w >= width && $0.h >= height } ?? sized.last)?.name
    }

    /// XFCE's `xfce4-desktop.xml`: the last picture it was given.
    public static func xfce(_ xml: String) -> String? {
        xml.components(separatedBy: "name=\"last-image\"").dropFirst().lazy.compactMap { rest in
            rest.components(separatedBy: "value=\"").dropFirst().first?.components(separatedBy: "\"").first.flatMap(path)
        }.first
    }

    public static func isShown(_ path: String) -> Bool { path.hasSuffix("TranscodedWallpaper") || kinds.contains((path as NSString).pathExtension.lowercased()) }
}
