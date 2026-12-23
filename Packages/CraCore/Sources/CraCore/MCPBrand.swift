import Foundation

/// What the app agents drive is called, in the words written for them: the tools' descriptions, the errors, the command's help.
/// They say "Cra" in the code; the Windows and Linux shell and its helper set "Yor" as they start. What a page or a tab says is
/// never changed.
public enum MCPBrand {
    public static var name: String {
        get { here ?? installed }
        set { installed = newValue }
    }
    nonisolated(unsafe) private static var installed = "Cra"
    /// The name for one task alone: a test's.
    @TaskLocal static var here: String?

    /// The server's name in an agent's settings, and the command's.
    public static func command(dev: Bool) -> String { name.lowercased() + (dev ? "-dev" : "") }

    public static func words(_ text: String) -> String {
        guard name != "Cra" else { return text }
        var text = text
        for (mac, here) in macs where text.contains(mac) { text = text.replacingOccurrences(of: mac, with: here) }
        var out = "", rest = text[...]
        while let at = rest.range(of: "[Cc]ra", options: .regularExpression) {
            let before = rest[..<at.lowerBound], after = rest[at.upperBound...], found = rest[at]
            func inWord(_ c: Character?) -> Bool { c.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false }
            let last = before.last ?? out.last
            out += before
            // Not part of another word, nor the data folder's name, which is Cra's.
            out += inWord(last) || inWord(after.first) || after.hasPrefix("://") || found == "Cra" && last == "/" ? found : Substring(found == "Cra" ? name : name.lowercased())
            rest = after
        }
        return out + rest
    }

    /// What is the Mac's alone in those words, and what it is elsewhere.
    private static let macs = [("Mac editing shortcuts supported", "editing shortcuts are held with Control"), ("⇧⌘T", "Ctrl+Shift+T"), ("current macOS user", "current user"),
                               ("macOS limit", "the system's limit"), (" (default false; no Safari engine)", " (default false)")]

    /// The same, in the texts of a value for JSON: a tool's schema.
    public static func words(in value: Any) -> Any {
        if name == "Cra" { return value }
        switch value {
        case let text as String: return words(text)
        case let list as [Any]: return list.map(words(in:))
        case let object as [String: Any]: return object.mapValues(words(in:))
        default: return value
        }
    }
}
