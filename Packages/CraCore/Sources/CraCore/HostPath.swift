import Foundation

/// What a whole path looks like on this computer: from "/", or on Windows from a drive.
public enum HostPath {
    #if os(Windows)
    public static let isWindows = true
    #else
    public static let isWindows = false
    #endif

    /// `C:/Users` or `C:\Users`: the shell has the first, a person types the second.
    static func startsAtDrive(_ path: String) -> Bool {
        let start = Array(path.utf8.prefix(3))
        return start.count == 3 && (start[0] | 0x20 >= 0x61 && start[0] | 0x20 <= 0x7A) && start[1] == 0x3A && (start[2] == 0x2F || start[2] == 0x5C)
    }

    public static func isAbsolute(_ path: String, windows: Bool = isWindows) -> Bool {
        path.hasPrefix("/") || windows && startsAtDrive(path)
    }

    /// The address of a file anywhere on this computer.
    static func fileURL(_ path: String, windows: Bool = isWindows) -> String {
        windows && startsAtDrive(path) ? driveURL(path) : "file://" + (path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path)
    }

    /// The address of a file on a drive: `file:///C:/Users/ada/a%20page.html`.
    static func driveURL(_ path: String) -> String {
        let path = path.replacingOccurrences(of: "\\", with: "/")
        return "file:///" + path.prefix(2) + (path.dropFirst(2).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "/")
    }
}
