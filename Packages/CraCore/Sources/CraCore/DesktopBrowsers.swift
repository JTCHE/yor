import Foundation

/// Where the browsers Cra imports from keep their data on Windows and Linux, and the names their passwords' key goes by.
///
/// The folders are those of Firefox's own importer (browser/components/migration/ChromeMigrationUtils.sys.mjs) for Arc, Brave,
/// Chrome, Chromium, Edge, Opera and Vivaldi, on both systems; yt-dlp's (yt_dlp/cookies.py) for Firefox, its Microsoft Store
/// package and its Flatpak and Snap. Others say where they come from.
public enum DesktopBrowsers {
    public enum System: Sendable { case linux, windows }

    public struct Browser: Equatable, Sendable {
        public let id: String
        public let name: String
        /// "Chrome" in "Chrome Safe Storage", the key's label in a Linux keyring; nil for a browser that keeps none there. On Windows
        /// the key is in the browser's own folder (`WindowsBrowserSecrets`), and this only says that there is one.
        public let keyring: String?
        /// The folder to read, tried in this order: the browser's own, then its Flatpak's and its Snap's, or its Microsoft Store
        /// package's. A folder's name ending in "*" is the one that begins so: a package's ends in a hash of its publisher.
        public let folders: [String]
    }

    /// The person's folders. `config`: $XDG_CONFIG_HOME, or %APPDATA%. `local`: %LOCALAPPDATA%.
    public struct Places: Sendable {
        public let home: String, config: String, local: String
        public init(home: String, config: String, local: String = "") { (self.home, self.config, self.local) = (home, config, local) }
    }

    /// Every browser Cra knows that exists on `system`.
    public static func all(_ system: System, _ at: Places) -> [Browser] {
        func linux(_ folder: String, flatpak: String? = nil, snap: String? = nil) -> [String] {
            ["\(at.config)/\(folder)"] + (flatpak.map { ["\(at.home)/.var/app/\($0)/config/\(folder)"] } ?? []) + (snap.map { ["\(at.home)/snap/\($0)"] } ?? [])
        }
        switch system {
        case .linux:
            return [
                Browser(id: "chrome", name: "Chrome", keyring: "Chrome", folders: linux("google-chrome", flatpak: "com.google.Chrome")),
                Browser(id: "brave", name: "Brave", keyring: "Brave",
                        folders: linux("BraveSoftware/Brave-Browser", flatpak: "com.brave.Browser", snap: "brave/current/.config/BraveSoftware/Brave-Browser")),
                Browser(id: "edge", name: "Edge", keyring: "Chromium", folders: linux("microsoft-edge", flatpak: "com.microsoft.Edge")),
                Browser(id: "opera", name: "Opera", keyring: "Chromium", folders: linux("opera", flatpak: "com.opera.Opera", snap: "opera/current/.config/opera")),
                Browser(id: "vivaldi", name: "Vivaldi", keyring: "Chrome", folders: linux("vivaldi", flatpak: "com.vivaldi.Vivaldi", snap: "vivaldi/current/.config/vivaldi")),
                Browser(id: "chromium", name: "Chromium", keyring: "Chromium", folders: linux("chromium", flatpak: "org.chromium.Chromium", snap: "chromium/common/chromium")),
                Browser(id: "helium", name: "Helium", keyring: "Chromium", folders: linux("net.imput.helium", flatpak: "net.imput.helium")),
                Browser(id: "firefox", name: "Firefox", keyring: nil,
                        // Firefox 147 and later follow $XDG_CONFIG_HOME; a profile made before stays where it was.
                        folders: ["\(at.home)/.mozilla/firefox", "\(at.config)/mozilla/firefox", "\(at.home)/.var/app/org.mozilla.firefox/.mozilla/firefox",
                                  "\(at.home)/.var/app/org.mozilla.firefox/config/mozilla/firefox", "\(at.home)/snap/firefox/common/.mozilla/firefox"]),
                Browser(id: "zen", name: "Zen", keyring: nil,
                        folders: ["\(at.home)/.zen", "\(at.config)/zen", "\(at.home)/.var/app/app.zen_browser.zen/.zen", "\(at.home)/.var/app/app.zen_browser.zen/config/zen"]),
            ]
        case .windows:
            func data(_ folder: String) -> [String] { ["\(at.local)/\(folder)/User Data"] }
            // Windows gives a packaged program an AppData of its own.
            func package(_ name: String, _ folder: String) -> String { "\(at.local)/Packages/\(name)_*/LocalCache/\(folder)" }
            return [
                Browser(id: "arc", name: "Arc", keyring: "Arc", // StorableSidebar.json here, "User Data" beside it: github.com/iamfitsum/arc-export-windows.
                        folders: [package("TheBrowserCompany.Arc", "Local/Arc")]),
                // As its maker's own Raycast extension finds it (raycast/extensions, extensions/dia/src/platform.ts).
                Browser(id: "dia", name: "Dia", keyring: "Dia", folders: [package("TheBrowserCompany.Dia", "Local/Dia/User Data")] + data("Dia")),
                Browser(id: "chrome", name: "Chrome", keyring: "Chrome", folders: data("Google/Chrome")),
                Browser(id: "brave", name: "Brave", keyring: "Brave", folders: data("BraveSoftware/Brave-Browser")),
                Browser(id: "edge", name: "Edge", keyring: "Edge", folders: data("Microsoft/Edge")),
                Browser(id: "opera", name: "Opera", keyring: "Opera", folders: ["\(at.config)/Opera Software/Opera Stable"]),
                Browser(id: "operagx", name: "Opera GX", keyring: "Opera GX", folders: ["\(at.config)/Opera Software/Opera GX Stable"]),
                Browser(id: "vivaldi", name: "Vivaldi", keyring: "Vivaldi", folders: data("Vivaldi")),
                Browser(id: "chromium", name: "Chromium", keyring: "Chromium", folders: data("Chromium")),
                Browser(id: "helium", name: "Helium", keyring: "Helium", folders: data("imput/Helium")),
                Browser(id: "firefox", name: "Firefox", keyring: nil, folders: ["\(at.config)/Mozilla/Firefox", package("Mozilla.Firefox", "Roaming/Mozilla/Firefox")]),
                // MOZ_APP_PROFILE (zen-browser/desktop, src/toolkit/moz-configure.patch), which nsXREDirProvider puts in %APPDATA%.
                Browser(id: "zen", name: "Zen", keyring: nil, folders: ["\(at.config)/zen"]),
            ]
        }
    }
}

extension DesktopBrowsers.Browser {
    /// The folder to read: the first that is there, else its own, which isn't. Asks about the folders themselves, nothing in them;
    /// `list` has the names in the one where a package's is looked for.
    public func folder(exists: (String) -> Bool, list: (String) -> [String] = { _ in [] }) -> String {
        for folder in folders {
            if let found = Self.named(folder, list).first(where: exists) { return found }
        }
        return folders[0]
    }

    private static func named(_ folder: String, _ list: (String) -> [String]) -> [String] {
        let parts = folder.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard let at = parts.firstIndex(where: { $0.hasSuffix("*") }) else { return [folder] }
        let start = parts[at].dropLast().lowercased()
        return list(parts[..<at].joined(separator: "/")).filter { $0.lowercased().hasPrefix(start) }.sorted()
            .map { (parts[..<at] + [$0] + parts[(at + 1)...]).joined(separator: "/") }
    }
}

/// The interface's words for this computer, where the shared files say "Mac".
public enum DesktopWords {
    public static func onThisComputer(_ text: String, _ system: DesktopBrowsers.System = .linux, in catalog: L10nCatalog = L10n.catalog) -> String {
        let own = { (words: String) in catalog.lookup(words) }
        let text = catalog.language == "en" ? text : text.replacingOccurrences(of: own(L10n.key("this Mac")), with: own(L10n.key("this computer")))
            .replacingOccurrences(of: own(L10n.key("macOS did not unlock")), with: own(system == .windows ? L10n.key("Windows did not unlock") : L10n.key("Your keyring did not unlock")))
        // What isn't translated yet is still English.
        return text.replacingOccurrences(of: "this Mac", with: "this computer")
            .replacingOccurrences(of: "macOS did not unlock", with: system == .windows ? "Windows did not unlock" : "Your keyring did not unlock")
    }

    /// Windows' browsers lock their cookies while they are open.
    public static func closeFirst(_ browser: String) -> String { L10n.tr("\(browser) is open and has its cookies locked. Close it, then try again.") }
}
