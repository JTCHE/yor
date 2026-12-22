import CraCore
import Foundation

/// Background ▸ Desktop Wallpaper on the home page: the file of the desktop's picture, read where the system keeps it.
enum Wallpaper {
    /// The file, and when it last changed: Windows writes each picture over the last.
    struct File: Equatable, Sendable { var path: String; var changed: Double }

    static func find(dark: Bool, screen: CGSize) -> File? {
        guard let path = path(dark: dark, screen: screen), DesktopWallpaper.isShown(path),
              let has = try? FileManager.default.attributesOfItem(atPath: path), let size = has[.size] as? NSNumber, (1...DesktopWallpaper.limit).contains(size.intValue) else { return nil }
        return File(path: path, changed: (has[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)
    }

    #if os(Linux)
    private static func path(dark: Bool, screen: CGSize) -> String? {
        let env = ProcessInfo.processInfo.environment
        // A test's own.
        if let test = env["CRA_TEST_WALLPAPER"] { return test }
        let config = env["XDG_CONFIG_HOME"].flatMap { $0.isEmpty ? nil : $0 } ?? "\(NSHomeDirectory())/.config"
        func read(_ file: String) -> String? { try? String(contentsOfFile: "\(config)/\(file)", encoding: .utf8) }
        switch DesktopWallpaper.source(desktop: env["XDG_CURRENT_DESKTOP"] ?? "") {
        case .plasma: return read("plasma-org.kde.plasma.desktop-appletsrc").flatMap(DesktopWallpaper.plasma).flatMap { whole($0, dark: dark, screen) }
        case .xfce: return read("xfce4/xfconf/xfce-perchannel-xml/xfce4-desktop.xml").flatMap(DesktopWallpaper.xfce)
        case .settings(let schema, let darkKey):
            return (dark ? darkKey.flatMap { ask(schema, $0) } : nil) ?? ask(schema, "picture-uri")
        case nil: return nil
        }
    }

    /// Plasma's pictures come as folders, some with one for the dark.
    private static func whole(_ path: String, dark: Bool, _ screen: CGSize) -> String? {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isFolder) else { return nil }
        guard isFolder.boolValue else { return path }
        for folder in (dark ? ["contents/images_dark"] : []) + ["contents/images"] {
            let at = (path as NSString).appendingPathComponent(folder), names = (try? FileManager.default.contentsOfDirectory(atPath: at)) ?? []
            if let best = DesktopWallpaper.best(of: names, width: Int(screen.width), height: Int(screen.height)) { return "\(at)/\(best)" }
        }
        return nil
    }

    private static func ask(_ schema: String, _ key: String) -> String? {
        let run = Process(), out = Pipe()
        run.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        run.arguments = ["gsettings", "get", schema, key]
        (run.standardOutput, run.standardError) = (out, FileHandle.nullDevice)
        guard (try? run.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        run.waitUntilExit()
        return run.terminationStatus == 0 ? DesktopWallpaper.path(String(decoding: data, as: UTF8.self)) : nil
    }
    #else
    private static func path(dark: Bool, screen: CGSize) -> String? { ProcessInfo.processInfo.environment["APPDATA"].map(DesktopWallpaper.windows) }
    #endif
}

extension Shared {
    /// Looks again as a home page comes on screen.
    func lookForWallpaper(screen: CGSize) {
        let dark = systemDark
        Task { @MainActor [weak self] in
            let found = await Task.detached(priority: .utility) { Wallpaper.find(dark: dark, screen: screen) }.value
            if let self, wallpaper != found { wallpaper = found }
        }
    }
}
