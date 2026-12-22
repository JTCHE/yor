import Foundation

/// `yor://` on Windows and Linux. Typed in the command bar, yor://<page> is Chromium's chrome://<page> (ChromePageAddress) and a few
/// names Chromium doesn't have are places of the app. Opened from another program it can also do what the Mac's cra:// does for
/// anyone (AppDelegate.isUserFacing: the command bar, a web page opened in a space). A web page's link, which a click must follow,
/// opens a page and nothing else.
public enum DesktopAddress: Equatable, Sendable {
    /// Chromium's page, by its chrome:// address.
    case page(String)
    /// A command of the app (KeyBindings).
    case place(String)
    case commandBar(query: String?, editing: Bool)
    case open(String, space: UUID?, background: Bool, little: Bool)
    /// The Mac's cra://dismiss.
    case dismiss

    static let places = ["library": "openLibrary", "archive": "showArchive", "media": "viewMedia", "boosts": "viewBoosts", "easels": "viewEasels",
                         "spaces": "manageSpaces", "preferences": "settings", "shortcuts": "essentialShortcuts"]
    /// The commands `places` name, each a KeyBindings action.
    public static var placeCommands: Set<String> { Set(places.values) }
    /// Pages with something to see. chrome://restart, chrome://quit and the ones that crash do things as they open: only typed.
    static let pages: Set<String> = ["settings", "history", "downloads", "extensions", "bookmarks", "password-manager", "apps", "flags", "version", "credits",
                                     "about", "help", "gpu", "accessibility"]

    /// The place a typed address, or what the command bar made of it (chrome://archive), names; nil for anything else.
    public static func place(typed url: String) -> String? {
        let lower = url.trimmingCharacters(in: .whitespaces).lowercased()
        return [ChromePageAddress.chromePrefix, DesktopBrand.yor.scheme + "://"].first(where: lower.hasPrefix).flatMap { places[name(lower.dropFirst($0.count))] }
    }

    public static func isLink(_ url: String) -> Bool { url.trimmingCharacters(in: .whitespaces).lowercased().hasPrefix(DesktopBrand.yor.scheme + ":") }

    /// What a link from another program, or a clicked one of a web page, does; nil: nothing.
    public static func outside(_ link: String, fromPage: Bool) -> DesktopAddress? {
        guard isLink(link) else { return nil }
        let link = link.trimmingCharacters(in: .whitespaces)
        var rest = link.dropFirst(DesktopBrand.yor.scheme.count + 1)
        while rest.hasPrefix("/") { rest = rest.dropFirst() }
        let path = rest.prefix { $0 != "?" && $0 != "#" }
        let first = path.prefix { $0 != "/" }.lowercased()
        // Letters, digits, "-" and "_": nothing a page could read as more than its own name. What follows "?" and "#" stays out.
        if pages.contains(first), path.unicodeScalars.allSatisfy({ $0.isASCII && ($0.properties.isAlphabetic || ("0"..."9").contains($0) || "/-_".unicodeScalars.contains($0)) }) {
            let page = path.dropFirst(first.count)
            return .page(ChromePageAddress.chromePrefix + (first == "about" ? "version" : first == "help" ? "settings/help" : first) + (first == "about" || first == "help" ? "" : page))
        }
        if let place = places[name(path)] { return fromPage ? nil : .place(place) }
        guard !fromPage else { return nil }
        let items = URLComponents(string: "yor://x?" + (link.split(separator: "?", maxSplits: 1).dropFirst().first.map(String.init) ?? ""))?.queryItems ?? []
        let value = { (name: String) in items.first { $0.name == name }?.value }
        switch name(path) {
        case "commandbar": return .commandBar(query: value("query"), editing: value("mode") == "edit")
        case "dismiss": return .dismiss
        case "open":
            guard let url = value("url"), let parts = URLComponents(string: url), ["http", "https"].contains(parts.scheme?.lowercased() ?? ""), parts.host?.isEmpty == false else { return nil }
            return .open(url, space: value("space").flatMap(UUID.init(uuidString:)), background: value("background") == "1", little: value("little") == "1")
        default: return nil
        }
    }

    private static func name(_ path: some StringProtocol) -> String {
        var name = String(path).lowercased()
        while name.hasSuffix("/") { name.removeLast() }
        return name
    }
}
