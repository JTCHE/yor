import Foundation

/// The user's own folders on Linux, which each system names in its language ("Images", "Téléchargements") in
/// `user-dirs.dirs`. Foundation there keeps the quotes and the `$HOME` of that file in the path, and takes the home
/// folder from the password file rather than from HOME, as every other program does.
public enum DesktopFolders {
    public enum Folder: String, CaseIterable, Sendable {
        case documents = "DOCUMENTS", desktop = "DESKTOP", downloads = "DOWNLOAD", pictures = "PICTURES"

        /// Its name where the system says none.
        var plain: String {
            switch self {
            case .documents: "Documents"
            case .desktop: "Desktop"
            case .downloads: "Downloads"
            case .pictures: "Pictures"
            }
        }
    }

    /// Where `folder` is by user-dirs.dirs' text: `XDG_PICTURES_DIR="$HOME/Images"` or an absolute path, the last such
    /// line. One that is the home folder itself is how a folder is turned off: its plain name, as Chrome does.
    public static func path(_ folder: Folder, file: String?, home: String) -> String {
        func trimmed(_ path: String) -> String { path.count > 1 && path.hasSuffix("/") ? trimmed(String(path.dropLast())) : path }
        let home = trimmed(home), plain = (home == "/" ? "" : home) + "/" + folder.plain
        var found = plain
        for line in (file ?? "").split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2, parts[0] == "XDG_\(folder.rawValue)_DIR", let value = quoted(parts[1]) else { continue }
            let path = value == "$HOME" || value.hasPrefix("$HOME/") ? (home == "/" ? "" : home) + value.dropFirst(5) : value
            guard path.hasPrefix("/") else { continue }
            found = trimmed(path) == home ? plain : trimmed(path)
        }
        return found
    }

    /// What is between a shell's double quotes, its escapes undone; nil: no such word.
    private static func quoted(_ text: String) -> String? {
        guard text.first == "\"" else { return nil }
        var word = "", escaped = false
        for each in text.dropFirst() {
            if escaped { word.append(each); escaped = false } else if each == "\\" { escaped = true } else if each == "\"" { return word } else { word.append(each) }
        }
        return nil
    }

    #if os(Linux)
    /// This process's.
    public static func url(_ folder: Folder, environment: [String: String] = ProcessInfo.processInfo.environment) -> URL {
        func absolute(_ key: String) -> String? { environment[key].flatMap { $0.hasPrefix("/") ? $0 : nil } }
        let home = absolute("HOME") ?? NSHomeDirectory(), config = absolute("XDG_CONFIG_HOME") ?? home + "/.config"
        let file = try? String(contentsOfFile: config + "/user-dirs.dirs", encoding: .utf8)
        return URL(fileURLWithPath: path(folder, file: file, home: home), isDirectory: true)
    }
    #else
    public static func url(_ folder: Folder) -> URL? {
        let which: FileManager.SearchPathDirectory = switch folder {
        case .documents: .documentDirectory
        case .desktop: .desktopDirectory
        case .downloads: .downloadsDirectory
        case .pictures: .picturesDirectory
        }
        return FileManager.default.urls(for: which, in: .userDomainMask).first
    }
    #endif
}
