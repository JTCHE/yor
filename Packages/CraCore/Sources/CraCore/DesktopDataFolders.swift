import Foundation

/// Where Windows' and Linux's app keeps the person's things, which were in Cra's folders until it was called Yor (docs/yor-name.md).
/// An old folder is renamed, never copied and never deleted: on one disk that is a single step, so a computer switched off halfway
/// has it under one name or the other, and renaming it back undoes it. When it can't be, because the old app is open or
/// the file system refuses, it is used where it is and tried again at the next start.
public enum DesktopDataFolders {
    public struct Pair: Equatable, Sendable {
        public var old, new: String
        public init(old: String, new: String) { (self.old, self.new) = (old, new) }
    }
    /// The engine's profile (settings, sign-ins, passwords, extensions), the shell's own files (spaces, tabs), and the cache.
    public struct Linux: Equatable, Sendable {
        public var profile, support, cache: Pair
        public var all: [Pair] { [profile, support, cache] }
    }
    /// The engine's folder in `profile`: beside Chromium's own name, as on the Mac.
    public static let engine = "Chromium"
    /// Left in a folder that was moved.
    public static let trace = "moved-from-cra.txt"

    /// The XDG folders. A variable counts only when it is a whole path, as the specification has it.
    public static func linux(home: String, environment: [String: String]) -> Linux {
        func folder(_ variable: String, _ usual: String) -> String { environment[variable].flatMap { $0.hasPrefix("/") ? $0 : nil } ?? "\(home)/\(usual)" }
        let config = folder("XDG_CONFIG_HOME", ".config"), data = folder("XDG_DATA_HOME", ".local/share"), cache = folder("XDG_CACHE_HOME", ".cache")
        return Linux(profile: .init(old: "\(config)/cra", new: "\(config)/yor"), support: .init(old: "\(data)/Cra", new: "\(data)/Yor"), cache: .init(old: "\(cache)/cra", new: "\(cache)/yor"))
    }

    public enum Folder: Sendable { case missing, empty, full }
    public enum Step: Equatable, Sendable { case use(String), move }
    /// `old` in use: a browser that is open has its files. Yor's own folder always goes first: with both there, Cra's is another
    /// app's, or what somebody put back, and stays as it is.
    public static func step(_ pair: Pair, old: Folder, new: Folder, inUse: Bool) -> Step {
        if new == .full || old != .full { return .use(pair.new) }
        return inUse ? .use(pair.old) : .move
    }

    /// Windows' rule for the shell's files, once yor.exe has chosen the same folder (engine/chromium/hooks/yor_data_folder.h).
    public static func windows(local: String, exists: (String) -> Bool) -> String {
        let new = "\(local)/Yor", old = "\(local)/Cra"
        return !exists(new) && exists(old) ? old : new
    }

    /// Whether the browser that holds this profile still runs, from its SingletonLock, a link to "computer-process". One of another
    /// computer (a home folder on the network) can't be asked: it does.
    public static func holds(lock: String?, computer: String, runs: (Int32) -> Bool) -> Bool {
        guard let lock, let dash = lock.lastIndex(of: "-") else { return false }
        guard lock[..<dash] == computer, let process = Int32(lock[lock.index(after: dash)...]) else { return true }
        return runs(process)
    }

    #if !os(Windows)
    /// Moves what can be, and says which folder is each one's now.
    public static func settle(_ folders: Linux, computer: String, runs: (Int32) -> Bool = running, now: Date = Date()) -> (profile: String, support: String) {
        let files = FileManager.default
        func state(_ path: String) -> Folder {
            guard files.fileExists(atPath: path) else { return .missing }
            return (try? files.contentsOfDirectory(atPath: path)).map { $0.isEmpty ? .empty : .full } ?? .full
        }
        // Whichever of the two names the profile has by now.
        let inUse = [folders.profile.old, folders.profile.new].contains { profile in
            holds(lock: try? files.destinationOfSymbolicLink(atPath: "\(profile)/\(engine)/SingletonLock"), computer: computer, runs: runs)
        }
        func settled(_ pair: Pair) -> String {
            switch step(pair, old: state(pair.old), new: state(pair.new), inUse: inUse) {
            case .use(let path): return path
            case .move:
                // Refuses a folder with something in it, and so does rename: what another start of the app has just moved stays.
                _ = rmdir(pair.new)
                guard rename(pair.old, pair.new) == 0 else { return state(pair.new) == .full ? pair.new : pair.old }
                let words = "This folder was \(pair.old) until \(now.formatted(.iso8601)), when Cra became Yor. Nothing in it was changed.\nTo have it back: close Yor, then rename it.\n"
                try? Data(words.utf8).write(to: URL(fileURLWithPath: "\(pair.new)/\(trace)"))
                return pair.new
            }
        }
        let support = settled(folders.support), profile = settled(folders.profile)
        _ = settled(folders.cache)
        return (profile, support)
    }
    public static func running(_ process: Int32) -> Bool { kill(process, 0) == 0 || errno == EPERM }
    #endif

    // MARK: What names the program

    public static let oldEntry = "cra.desktop", entry = "yor.desktop"
    /// The names this program had, by which Foundation keeps UserDefaults: as Linux has it, and Windows.
    public static let oldPrograms = ["cra-browser", "chrome", "chrome.exe"]

    /// The desktop's list of the programs that open each kind of link (mimeapps.list), with Yor's entry where Cra's was; nil when
    /// there is nothing to change. A line that has both keeps the first.
    public static func associations(_ list: String) -> String? {
        guard list.contains(oldEntry) else { return nil }
        let lines = list.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            guard line.contains(oldEntry), let equals = line.firstIndex(of: "=") else { return String(line) }
            var seen: Set<String> = []
            let rest = line[line.index(after: equals)...]
            let entries = rest.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.map { $0 == oldEntry ? entry : $0 }.filter { seen.insert($0).inserted }
            return line[...equals] + entries.joined(separator: ";") + (rest.hasSuffix(";") ? ";" : "")
        }
        let out = lines.joined(separator: "\n")
        return out == list ? nil : out
    }

    /// A launcher of a site installed as an app, or the one that opens the app at login, whose command is an old program's that is gone;
    /// nil when it isn't one. `program`: this one.
    public static func launcher(_ text: String, program: String, exists: (String) -> Bool) -> String? {
        var changed = false
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            for key in ["Exec=", "TryExec="] where line.hasPrefix(key) {
                let command = line.dropFirst(key.count), quoted = command.hasPrefix("\"")
                let path = quoted ? command.dropFirst().prefix { $0 != "\"" } : command.prefix { $0 != " " }
                guard path.hasSuffix("/cra-browser") || path == "cra-browser", !exists(String(path)) else { continue }
                changed = true
                let after = command[path.endIndex...].dropFirst(quoted ? 1 : 0)
                let own = String(DesktopLoginItem.entry(program: program).split(separator: "\n").first { $0.hasPrefix("Exec=") }?.dropFirst(5) ?? "")
                return key + (own.contains(" ") || quoted ? own : String(own.dropFirst().dropLast())) + after
            }
            return String(line)
        }
        return changed ? lines.joined(separator: "\n") : nil
    }
}
