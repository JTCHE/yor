import Foundation

/// "Open Cra at login" on Linux: an entry in the desktop's autostart folder, as the XDG autostart specification has it.
public enum DesktopLoginItem {
    public static func file(config: String) -> String { "\(config)/autostart/cra.desktop" }

    /// `program`: Cra's own, quoted as the desktop entry specification asks.
    public static func entry(program: String) -> String {
        var quoted = ""
        for c in program {
            if "\"`$\\".contains(c) { quoted += "\\\\" }
            quoted += c == "%" ? "%%" : String(c)
        }
        return "[Desktop Entry]\nType=Application\nName=Cra\nExec=\"\(quoted)\"\nIcon=cra\nTerminal=false\nX-GNOME-Autostart-enabled=true\n"
    }

    /// Whether an entry that is there starts anything: a desktop turns one off by a line in it.
    public static func starts(_ entry: String) -> Bool {
        let lines = entry.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        return !lines.contains("hidden=true") && !lines.contains("x-gnome-autostart-enabled=false")
    }
}
