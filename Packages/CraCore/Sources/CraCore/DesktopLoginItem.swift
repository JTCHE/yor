import Foundation

/// "Open Cra at login" on Windows and Linux. On Linux: an entry in the desktop's autostart folder, as the XDG autostart
/// specification has it.
public enum DesktopLoginItem {
    public static func file(config: String) -> String { "\(config)/autostart/yor.desktop" }

    /// `program`: Cra's own, quoted as the desktop entry specification asks.
    public static func entry(program: String) -> String {
        var quoted = ""
        for c in program {
            if "\"`$\\".contains(c) { quoted += "\\\\" }
            quoted += c == "%" ? "%%" : String(c)
        }
        return "[Desktop Entry]\nType=Application\nName=Yor\nExec=\"\(quoted)\"\nIcon=yor\nTerminal=false\nX-GNOME-Autostart-enabled=true\n"
    }

    /// The entry Cra left, as Yor's: turned off, it stays off. nil: not one of its.
    public static func renamed(_ old: String, program: String) -> String? {
        guard old.contains("Name=Cra\n") else { return nil }
        let new = Dictionary(uniqueKeysWithValues: entry(program: program).split(separator: "\n").compactMap { line in line.firstIndex(of: "=").map { (String(line[..<$0]), String(line)) } })
        return old.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            line.firstIndex(of: "=").map { String(line[..<$0]) }.flatMap { ["Name", "Exec", "Icon"].contains($0) ? new[$0] : nil } ?? String(line)
        }.joined(separator: "\n")
    }

    /// Windows': a value of the person's own Run key, by this name. Task Manager's "Startup apps" keeps what it turned off beside it.
    public static let runKey = #"Software\Microsoft\Windows\CurrentVersion\Run"#
    public static let approvedKey = #"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run"#
    public static let valueName = "Yor"

    /// The command Windows runs: the program alone, quoted, since a folder's name may have a space.
    public static func command(program: String) -> String { "\"\(program)\"" }

    /// Whether a value of the Run key starts anything, given Task Manager's for it: its first byte is odd once turned off.
    public static func starts(command: String?, approved: [UInt8]?) -> Bool {
        command?.isEmpty == false && (approved?.first).map { $0 & 1 == 0 } ?? true
    }

    /// Whether an entry that is there starts anything: a desktop turns one off by a line in it.
    public static func starts(_ entry: String) -> Bool {
        let lines = entry.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        return !lines.contains("hidden=true") && !lines.contains("x-gnome-autostart-enabled=false")
    }
}
