#if !canImport(Darwin)
import Foundation

/// Which of Firefox's or Zen's profiles an import reads on Windows and Linux. profiles.ini names several: one for each
/// place the browser was installed in, and an empty one from a first run. The one in use is the one written to last.
public enum MozillaProfiles {
    /// The profiles' folders, relative to the browser's own or whole, those its installs open first. installs.ini has the
    /// installs again, and alone what a browser that couldn't write profiles.ini knows.
    public static func folders(profiles: String, installs: String = "", windows: Bool = HostPath.isWindows) -> [String] {
        let sections = read(profiles), installed = sections.filter { $0.name.hasPrefix("Install") } + read(installs)
        let named = sections.filter { $0.name.hasPrefix("Profile") }.sorted { $0.values["Default"] == "1" && $1.values["Default"] != "1" }
        var seen = Set<String>()
        return (installed.compactMap { $0.values["Default"] } + named.compactMap { $0.values["Path"] })
            .map { windows ? $0.replacingOccurrences(of: "\\", with: "/") : $0 }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// What a browser writes in its profile while it is used.
    public static let written = ["zen-sessions.jsonlz4", "sessionstore-backups/recovery.jsonlz4", "sessionstore.jsonlz4", "places.sqlite", "prefs.js"]

    /// Of folders with the date each was last written to, the latest; of two as late, the first.
    public static func inUse<Folder>(_ folders: [(folder: Folder, written: Date)]) -> Folder? {
        folders.reduce(nil as (folder: Folder, written: Date)?) { best, next in best.map { $0.written >= next.written } == true ? best : next }?.folder
    }

    private static func read(_ ini: String) -> [(name: String, values: [String: String])] {
        var sections: [(name: String, values: [String: String])] = []
        for raw in ini.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[") { sections.append((String(line.dropFirst().dropLast()), [:])) }
            else if let eq = line.firstIndex(of: "="), !sections.isEmpty {
                sections[sections.count - 1].values[String(line[..<eq])] = String(line[line.index(after: eq)...])
            }
        }
        return sections
    }
}
#endif
