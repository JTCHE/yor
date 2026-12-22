import CraCore
import Foundation

/// Settings ▸ Design ▸ App Icon, in its page's state.
struct AppIconState: Encodable {
    var current: String
    var name: String
    var marks = DesktopAppIcon.marks
    /// What the interface sends of a pick.
    var sizes = DesktopAppIcon.sizes
    /// The person's own, a PNG in base64.
    var own: String?
}

/// The icon picked (AppIconManager): its files for the desktop, and the engine told, whose windows and shortcuts have it.
@MainActor
enum AppIcon {
    private static var folder: URL { AppPaths.file("AppIcon") }
    private static func file(_ name: String) -> URL { folder.appendingPathComponent(name) }
    /// The person's own, kept while another is picked.
    private static var own: Data? { try? Data(contentsOf: file("own.png")) }
    static var state: AppIconState {
        let own = own, id = DesktopAppIcon.current(UserDefaults.standard.string(forKey: DesktopAppIcon.key), old: UserDefaults.standard.string(forKey: DesktopAppIcon.oldKey), hasOwn: own != nil)
        return .init(current: id, name: DesktopAppIcon.name(of: id), own: own?.base64EncodedString())
    }

    /// `pictures`: DesktopAppIcon.sizes', none for Cra's own.
    static func pick(_ id: String, pictures: [String]) -> Bool {
        let own = id == DesktopAppIcon.own
        guard own || DesktopAppIcon.marks.contains(where: { $0.id == id }) else { return false }
        if id == DesktopAppIcon.standard {
            for key in [DesktopAppIcon.key, DesktopAppIcon.oldKey] { UserDefaults.standard.removeObject(forKey: key) }
            for size in DesktopAppIcon.sizes { try? FileManager.default.removeItem(at: file("\(size).png")) }
            try? FileManager.default.removeItem(at: file("yor.ico"))
            restore()
            return true
        }
        guard let sized = DesktopAppIcon.pictures(pictures), let largest = sized.last else { return false }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (size, png) in sized { try png.write(to: file("\(size).png"), options: .atomic) }
            try DesktopAppIcon.ico(sized).write(to: file("yor.ico"), options: .atomic)
            if own { try largest.png.write(to: file("own.png"), options: .atomic) }
        } catch {
            CraLog.note("app icon: not written")
            return false
        }
        UserDefaults.standard.set(id, forKey: DesktopAppIcon.key)
        apply()
        return true
    }

    static func removeOwn() {
        if state.current == DesktopAppIcon.own { _ = pick(DesktopAppIcon.standard, pictures: []) }
        try? FileManager.default.removeItem(at: file("own.png"))
    }

    /// At a pick, and as Cra starts: an update puts its own back in the launcher and the shortcuts.
    static func apply() {
        guard state.current != DesktopAppIcon.standard else { return }
        #if !os(Windows)
        launcher { try? Data(contentsOf: file("\($0).png")) }
        #endif
        Shared.running?.tellEngine("appIcon", text: file("256.png").path, title: file("yor.ico").path)
    }

    private static func restore() {
        #if !os(Windows)
        // A Cra installed for this person alone has its icons there: the program's go back. Any other finds the system's.
        let program = (Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")).deletingLastPathComponent()
        let mine = FileManager.default.fileExists(atPath: program.appendingPathComponent("install.sh").path)
        launcher { mine ? try? Data(contentsOf: program.appendingPathComponent("linux/icons/\($0).png")) : nil }
        #endif
        Shared.running?.tellEngine("appIcon", text: "", title: "")
    }

    #if !os(Windows)
    /// Each size's picture where the desktop looks; none: taken away.
    private static func launcher(_ picture: (Int) -> Data?) {
        let files = FileManager.default, environment = ProcessInfo.processInfo.environment
        let data = environment["XDG_DATA_HOME"].flatMap { $0.hasPrefix("/") ? $0 : nil } ?? NSHomeDirectory() + "/.local/share"
        var changed = false
        for size in DesktopAppIcon.sizes {
            let to = URL(fileURLWithPath: DesktopAppIcon.launcherFile(size, data: data)), now = try? Data(contentsOf: to), new = picture(size)
            guard now != new else { continue }
            changed = true
            if let new {
                try? files.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? new.write(to: to, options: .atomic)
            } else { try? files.removeItem(at: to) }
        }
        guard changed else { return }
        // Desktops read the theme's folder again when its date changes, or through GTK's cache of it (install.sh).
        let theme = "\(data)/icons/hicolor"
        try? files.setAttributes([.modificationDate: Date()], ofItemAtPath: theme)
        guard files.fileExists(atPath: "\(theme)/icon-theme.cache") else { return }
        let cache = Process()
        cache.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        cache.arguments = ["gtk-update-icon-cache", "-q", "-t", "-f", theme]
        (cache.standardOutput, cache.standardError) = (FileHandle.nullDevice, FileHandle.nullDevice)
        try? cache.run()
    }
    #endif
}

extension Shell {
    /// `title`: the icon, `paths`: its pictures; "remove" takes the person's own away.
    func run(appIcon command: ShellCommand) -> Bool {
        guard let id = command.title else { return false }
        if id == "remove" { AppIcon.removeOwn() } else if !AppIcon.pick(id, pictures: command.paths ?? []) { return false }
        // Files and preferences, which nothing watches.
        shared.appIconTurns += 1
        return true
    }
}
