import CraCore
import Foundation

/// The person's folders (DesktopDataFolders), chosen once, before the first file is read.
enum DataFolders {
    /// CRA_DATA_DIR: a copy with a folder of its own, which leaves the person's alone.
    static var isOwn: Bool { ProcessInfo.processInfo.environment["CRA_DATA_DIR"]?.isEmpty == false }

    #if os(Windows)
    /// The one yor.exe chose as it started.
    static let support: URL = {
        let local = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let path = DesktopDataFolders.windows(local: local.path, exists: { FileManager.default.fileExists(atPath: $0) })
        return local.appendingPathComponent((path as NSString).lastPathComponent, isDirectory: true)
    }()
    #else
    private static let settled = {
        let folders = DesktopDataFolders.linux(home: NSHomeDirectory(), environment: ProcessInfo.processInfo.environment)
        var name = [CChar](repeating: 0, count: 256)
        gethostname(&name, name.count - 1)
        return DesktopDataFolders.settle(folders, computer: String(cString: name))
    }()
    static var support: URL { URL(fileURLWithPath: settled.support, isDirectory: true) }
    /// Chromium's.
    static var profile: String { "\(settled.profile)/\(DesktopDataFolders.engine)" }
    #endif

    /// What still names the old program, at each start: a package is installed for everybody, and only the person's own session can
    /// change their files. Nothing to do costs a look at four places.
    @MainActor static func renameTheRest() {
        guard !isOwn else { return }
        takePreferences()
        #if os(Linux)
        guard let program = try? FileManager.default.destinationOfSymbolicLink(atPath: "/proc/self/exe") else { return }
        let files = FileManager.default, environment = ProcessInfo.processInfo.environment
        func folder(_ variable: String, _ usual: String) -> String { environment[variable].flatMap { $0.hasPrefix("/") ? $0 : nil } ?? "\(NSHomeDirectory())/\(usual)" }
        let config = folder("XDG_CONFIG_HOME", ".config"), data = folder("XDG_DATA_HOME", ".local/share")
        func rewrite(_ path: String, _ change: (String) -> String?) {
            guard let text = try? String(contentsOfFile: path, encoding: .utf8), let new = change(text) else { return }
            // In place: these are links in some people's setups.
            guard let file = FileHandle(forWritingAtPath: path) else { return }
            defer { try? file.close() }
            try? file.write(contentsOf: Data(new.utf8))
            try? file.truncate(atOffset: UInt64(new.utf8.count))
        }
        let old = "\(config)/autostart/\(DesktopDataFolders.oldEntry)", new = DesktopLoginItem.file(config: config)
        if let text = try? String(contentsOfFile: old, encoding: .utf8), let entry = DesktopLoginItem.renamed(text, program: program) {
            if files.fileExists(atPath: new) || (try? entry.write(toFile: new, atomically: true, encoding: .utf8)) != nil { try? files.removeItem(atPath: old) }
        }
        // Only where the desktop knows Yor's entry: one unpacked by hand has none.
        let places = [data] + (environment["XDG_DATA_DIRS"].flatMap { $0.isEmpty ? nil : $0 } ?? "/usr/local/share:/usr/share").split(separator: ":").map(String.init)
        if places.contains(where: { files.fileExists(atPath: "\($0)/applications/\(DesktopDataFolders.entry)") }) {
            let lists = ((try? files.contentsOfDirectory(atPath: config)) ?? []).filter { $0.hasSuffix("mimeapps.list") }.map { "\(config)/\($0)" }
            for list in lists + ["\(data)/applications/mimeapps.list"] { rewrite(list, DesktopDataFolders.associations) }
        }
        for site in (try? files.contentsOfDirectory(atPath: "\(data)/applications")) ?? [] where site.hasPrefix("chrome-") && site.hasSuffix(".desktop") {
            rewrite("\(data)/applications/\(site)") { DesktopDataFolders.launcher($0, program: program, exists: files.fileExists(atPath:)) }
        }
        #endif
    }

    /// Foundation keeps UserDefaults under the program's name, which changed.
    @MainActor private static func takePreferences() {
        let taken = "tookCrasPreferences", ours = UserDefaults.standard
        guard !ours.bool(forKey: taken) else { return }
        for program in DesktopDataFolders.oldPrograms {
            for (key, value) in ours.persistentDomain(forName: program) ?? [:] where ours.object(forKey: key) == nil { ours.set(value, forKey: key) }
        }
        ours.set(true, forKey: taken)
        ours.synchronize()
    }
}

#if os(Linux)
@_cdecl("cra_shell_profile")
public func craShellProfile(_ out: UnsafeMutablePointer<CChar>?, _ size: Int32) -> Int32 {
    let path = Array(DataFolders.profile.utf8CString)
    guard let out, path.count <= size else { return 0 }
    for (n, byte) in path.enumerated() { out[n] = byte }
    return 1
}
#else
@_cdecl("cra_shell_profile")
public func craShellProfile(_ out: UnsafeMutablePointer<CChar>?, _ size: Int32) -> Int32 { 0 }
#endif
