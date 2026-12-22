import Foundation

/// Windows' place for the agents' server, where the Mac and Linux have a socket's file: a named pipe, one for each data folder
/// and person. Its name comes from the path the socket would have, which is what agents are given.
public enum MCPPipeName {
    public static func name(socketPath: String, user: String) -> String {
        // Windows' disk tells neither capitals nor its two slashes apart.
        let said = socketPath.replacingOccurrences(of: "\\", with: "/").lowercased() + "\n" + user
        let hash = said.utf8.reduce(UInt64(0xcbf2_9ce4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x100_0000_01b3 }
        let digits = String(hash, radix: 16)
        return #"\\.\pipe\yor-mcp-"# + String(repeating: "0", count: 16 - digits.count) + digits
    }

    /// Its owner and this person alone (`user`: their SID): not the other accounts, the apps Windows keeps apart, or another
    /// computer. Protected: nothing is inherited.
    public static func access(user: String) -> String { "O:\(user)D:P(A;;GA;;;\(user))" }

    /// A pipe has no way to say "nothing more from me" and still listen, as a socket's shutdown does: this byte says it. JSON
    /// never has it, in a text or out of one.
    public static let end: UInt8 = 4
}

/// Whether a file an agent names to upload is named whole.
public enum MCPUploadPath {
    #if os(Windows)
    public static let onWindows = true
    #else
    public static let onWindows = false
    #endif
    public static func isWhole(_ path: String, windows: Bool = onWindows) -> Bool {
        guard windows else { return path.hasPrefix("/") }
        // A drive's: not another computer's, which opening would sign in to, nor a device.
        let start = Array(path.utf8.prefix(3))
        return start.count == 3 && (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(start[0] | 0x20) && start[1] == UInt8(ascii: ":") && [UInt8(ascii: "\\"), UInt8(ascii: "/")].contains(start[2])
    }
}
