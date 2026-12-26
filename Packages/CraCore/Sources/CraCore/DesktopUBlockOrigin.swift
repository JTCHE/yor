import Foundation

/// uBlock Origin for the profiles it is shared with, on Windows and Linux (ExtensionSource.uBlockOriginReleases, #2521): the
/// package its update manifest names. Read here without an XML parser: FoundationXML needs a libxml2 that differs between distributions.
public enum DesktopUBlockOrigin {
    /// A package bigger than this isn't uBlock Origin (1.77.4's is 6 MB).
    public static let maxBytes = 32 << 20

    /// Nil when it names another app, or a package anywhere but uBlock Origin's own releases.
    public static func package(updateManifest xml: String) -> URL? {
        let plain = xml.replacingOccurrences(of: "<!--[\\s\\S]*?(-->|$)", with: "", options: .regularExpression)
        guard let tags = try? NSRegularExpression(pattern: "<(/?)(app|updatecheck)\\b([^<>]*)>") else { return nil }
        var inApp = false
        for tag in tags.matches(in: plain, range: NSRange(plain.startIndex..., in: plain)) {
            let part = (1...3).map { Range(tag.range(at: $0), in: plain).map { String(plain[$0]) } ?? "" }
            if part[1] == "app" {
                inApp = part[0].isEmpty && attribute("appid", part[2]) == UBlockOrigin.extensionID
            } else if inApp, part[0].isEmpty {
                return attribute("codebase", part[2]).flatMap(UBlockOrigin.releaseURL)
            }
        }
        return nil
    }

    private static func attribute(_ name: String, _ words: String) -> String? {
        guard let at = words.range(of: "(^|\\s)\(name)\\s*=\\s*(\"[^\"]*\"|'[^']*')", options: .regularExpression) else { return nil }
        return words[at].split(separator: "=", maxSplits: 1).last.map { String($0.trimmingCharacters(in: .whitespaces).dropFirst().dropLast()) }
    }

    /// Whether a file's first bytes say it is uBlock Origin's; Chrome checks the signature behind them.
    public static func isPackage(_ start: Data) -> Bool { CrxPackage.extensionID([UInt8](start.prefix(64 << 10))) == UBlockOrigin.extensionID }
}
