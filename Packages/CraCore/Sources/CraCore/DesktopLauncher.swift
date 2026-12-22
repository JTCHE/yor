import Foundation

/// The menu of Yor's icon in the taskbar or the dock, where the Mac has the Dock's: the jump list on Windows, the desktop entry's
/// actions on Linux. New Window and New Incognito Window are there already (Chromium's, desktop/linux/cra.desktop); here are the spaces.
public enum DesktopLauncher {
    /// Starts Yor with the switch --`name`=`value`, or --`name` (cra_desktop/taskbar.cc).
    public struct Row: Codable, Equatable, Sendable {
        public var title: String
        public var name: String
        public var value: String
    }
    /// Longer, the menu is more than the taskbar shows at once.
    public static let spaces = 8

    public static func rows(_ list: [(id: UUID, title: String)]) -> [Row] {
        list.count < 2 ? [] : list.prefix(spaces).map { .init(title: $0.title.isEmpty ? L10n.tr("Space") : $0.title, name: "space", value: $0.id.uuidString) }
    }
    /// Windows' jump list.
    public static func jumpList(_ list: [(id: UUID, title: String)]) -> [Row] {
        [.init(title: L10n.tr("New Little Window"), name: "new-little-window", value: "")] + rows(list)
    }

    // MARK: Linux

    /// On the entry Yor writes beside the system's: a package's own is not the person's to change.
    static let mark = "X-Yor-Copy=true"

    public enum Change: Equatable, Sendable { case none, write(String), remove }

    /// The person's own desktop entry, with their spaces. `own`: the one they have; `system`: the one a package installed; `folder`:
    /// where this program runs from, since an entry that starts another one is left alone.
    public static func change(own: String?, system: String?, folder: String, spaces: [(id: UUID, title: String)]) -> Change {
        let copied = own.map { $0.split(separator: "\n").contains { $0 == mark } } ?? true
        guard let base = copied ? system : own, let program = program(base), folderOf(program) == folder else {
            // The package is gone, or is another one's now.
            return own != nil && copied && system == nil ? .remove : .none
        }
        let rows = rows(spaces)
        if copied, rows.isEmpty { return own == nil ? .none : .remove }
        let entry = entry(base, program: program, rows: rows, copy: copied)
        return entry == own ? .none : .write(entry)
    }

    /// What Exec starts, as it is written, without the place of the links.
    private static func program(_ entry: String) -> String? {
        guard var line = entry.components(separatedBy: "\n").first(where: { $0.hasPrefix("Exec=") })?.dropFirst(5) else { return nil }
        if let field = line.range(of: " %") { line = line[..<field.lowerBound] }
        return line.isEmpty ? nil : String(line)
    }
    private static func path(_ program: String) -> String { program.trimmingCharacters(in: ["\""]) }
    private static func folderOf(_ program: String) -> String { path(program).split(separator: "/", omittingEmptySubsequences: false).dropLast().joined(separator: "/") }

    private static func entry(_ base: String, program: String, rows: [Row], copy: Bool) -> String {
        // Without what was added before.
        var out: [String] = [], skips = false
        for line in base.components(separatedBy: "\n") {
            if line.hasPrefix("[") { skips = line.hasPrefix("[Desktop Action space-") }
            if skips { continue }
            guard line.hasPrefix("Actions=") else { out.append(line); continue }
            let actions = line.dropFirst(8).split(separator: ";").map(String.init).filter { !$0.hasPrefix("space-") }
            out.append("Actions=" + (actions + rows.map { "space-\($0.value)" }).map { $0 + ";" }.joined())
            // Hidden once the package is gone.
            if copy { out += ["TryExec=\(path(program))", mark] }
        }
        while out.last?.isEmpty == true { out.removeLast() }
        for row in rows { out += ["", "[Desktop Action space-\(row.value)]", "Name=\(escaped(row.title))", "Exec=\(program) --\(row.name)=\(row.value)"] }
        return out.joined(separator: "\n") + "\n"
    }

    private static func escaped(_ name: String) -> String {
        name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\r", with: " ").replacingOccurrences(of: "\n", with: " ")
    }
}

/// How many files download, on Yor's icon (the Mac's Dock tile, cra-download-dock-badge.patch).
public struct DownloadBadge: Equatable, Sendable {
    public var count: Int
    /// In hundredths: each one is told to the whole desktop.
    public var hundredths: Int

    public init(_ live: [DownloadList.Live]) {
        count = live.filter(\.running).count
        hundredths = Int((DownloadList.progress(live) ?? 0) * 100)
    }
    /// For those who don't see it.
    public var aloud: String { count == 1 ? L10n.tr("1 file is downloading") : L10n.tr("\(count) files are downloading") }
}
