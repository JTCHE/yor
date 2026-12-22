import Foundation

/// The browser that opened links before Cra, for "Try It for a Week" on Windows and Linux: what the system calls it, and its name.
public enum DesktopOtherBrowser {
    /// The answer of `xdg-settings get default-web-browser`: a desktop entry's file, but Cra's own or none.
    public static func entry(answered text: String, own: String) -> String? {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.hasSuffix(".desktop"), name != own, !name.contains("/"), !name.hasPrefix("-"), name.count > 8 else { return nil }
        return name
    }

    /// Where a desktop entry may be, the person's own first.
    public static func places(of entry: String, home: String, environment: [String: String]) -> [String] {
        func set(_ name: String) -> String? { environment[name].flatMap { $0.isEmpty ? nil : $0 } }
        let folders = [set("XDG_DATA_HOME") ?? "\(home)/.local/share"] + (set("XDG_DATA_DIRS") ?? "/usr/local/share:/usr/share").split(separator: ":").map(String.init)
        return folders.map { "\($0)/applications/\(entry)" }
    }

    /// The name in a desktop entry's own group: a browser's is the same in every language.
    public static func name(inEntry text: String) -> String? {
        var own = false
        for line in text.split(whereSeparator: \.isNewline).map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if line.hasPrefix("[") { own = line == "[Desktop Entry]" }
            guard own, line.hasPrefix("Name"), let equals = line.firstIndex(of: "="), line[..<equals].trimmingCharacters(in: .whitespaces) == "Name" else { continue }
            let name = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
            return name.isEmpty ? nil : name
        }
        return nil
    }

    /// Windows': what has the person's https links.
    public static let choiceKey = #"Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice"#
    public static let choiceValue = "ProgId"

    /// The name of the browser that has links by this ProgId; nil for one that isn't known.
    public static func name(progID: String) -> String? {
        let known = ["ChromeHTML": "Google Chrome", "MSEdgeHTM": "Microsoft Edge", "FirefoxURL": "Firefox", "BraveHTML": "Brave", "OperaStable": "Opera", "OperaGXStable": "Opera GX",
                     "VivaldiHTM": "Vivaldi", "ArcHTML": "Arc", "ZenURL": "Zen", "ChromiumHTM": "Chromium"]
        // One of several installs has its own after a dash or a dot.
        return known[progID] ?? known[String(progID.prefix { $0 != "-" && $0 != "." })]
    }
}
