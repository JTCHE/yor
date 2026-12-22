import Foundation

/// What the Windows and Linux app is called. Its code, its text and the Mac's files it shares say "Cra", so that Cra's new
/// versions merge as they are; the name changes where a text leaves for the person: `L10nCatalog.brand`, and `named` in
/// desktop/ui/src/l10n.ts, which follows the same rule. The Mac's catalog has none and shows "Cra".
public struct DesktopBrand: Equatable, Sendable {
    public var name: String
    /// Its addresses': "yor" for yor://settings.
    public var scheme: String

    public init(name: String, scheme: String) { (self.name, self.scheme) = (name, scheme) }
    public static let yor = DesktopBrand(name: "Yor", scheme: "yor")

    /// What it was called until 0.1.0-alpha.4.
    public static let before = "Cra"

    /// After the name, what makes it the Mac's browser, which keeps it. In every language of resources/l10n.
    public static let macs = [" by Victor", " de Victor", " for Mac", " pour Mac", " (Mac)"]
    /// Just before the name: a folder's (“Cra”, /Cra), which the Mac reads by that name, or another word's end.
    static let folder: Set<Character> = ["“", "/", "\\", "-", "_", "."]

    /// `text`, a format before its values go in: a page's title that says "Cra" stays as it is.
    public func words(_ text: String) -> String {
        var out = text
        if text.contains(Self.before) { out = renamed(text) }
        if out.contains("://") {
            for theirs in ["chrome://", "cra://"] { out = out.replacingOccurrences(of: theirs, with: "\(scheme)://") }
        }
        return out
    }

    /// Export Spaces' file (SidebarExport): its title and its first comment, not the names of the spaces and tabs after them.
    public func exported(_ html: String) -> String {
        guard let end = html.range(of: "</H1>") else { return html }
        return words(String(html[..<end.lowerBound])) + html[end.lowerBound...]
    }

    private func renamed(_ text: String) -> String {
        var out = "", rest = text[...]
        while let at = rest.range(of: Self.before) {
            let before = rest[..<at.lowerBound], after = rest[at.upperBound...], last = before.last ?? out.last
            let inWord = after.first.map { $0.isLetter || $0.isNumber || $0 == "_" } ?? false || last.map { $0.isLetter || $0.isNumber } ?? false
            // « Cra », with the space French puts there.
            let quoted = last.map(Self.folder.contains) ?? false || before.hasSuffix("« ") || before.hasSuffix("«\u{A0}") || before.hasSuffix("«\u{202F}")
            out += before
            out += inWord || quoted || Self.macs.contains(where: after.hasPrefix) ? Self.before : name
            rest = after
        }
        return out + rest
    }
}
