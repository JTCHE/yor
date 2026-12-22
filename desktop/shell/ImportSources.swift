#if !canImport(Darwin)
import AppKit
import CraCore
import Foundation

// Other browsers on Windows and Linux: the list BrowserSources.swift has for the Mac, and what the importers ask of the Mac app.

extension ImportSource {
    /// Arc's fixtures and Zen's (CRA_ARC_DIR, CRA_ZEN_DIR) as on the Mac; CRA_IMPORT_HOME is a made-up person's home folder.
    static let allCases: [ImportSource] = {
        let env = ProcessInfo.processInfo.environment, test = env["CRA_IMPORT_HOME"]
        let home = test ?? FileManager.default.homeDirectoryForCurrentUser.path
        // What `ChromiumCrypto.keychainSecret` looks the key up by.
        #if os(Windows)
        let account = { (_: DesktopBrowsers.Browser, folder: URL) in folder.path }
        let browsers = DesktopBrowsers.all(.windows, .init(home: home, config: (test == nil ? env["APPDATA"] : nil) ?? "\(home)/AppData/Roaming",
                                                         local: (test == nil ? env["LOCALAPPDATA"] : nil) ?? "\(home)/AppData/Local"))
        #else
        let account = { (b: DesktopBrowsers.Browser, _: URL) in b.keyring?.lowercased() ?? "" }
        let browsers = DesktopBrowsers.all(.linux, .init(home: home, config: test == nil ? env["XDG_CONFIG_HOME"] ?? "\(home)/.config" : "\(home)/.config"))
        #endif
        return browsers.map { b in
            let folder = URL(fileURLWithPath: b.folder { FileManager.default.fileExists(atPath: $0) }, isDirectory: true)
            let kind: Kind = switch b.id { case "arc": .arc; case "firefox": .firefox; case "zen": .zen; default: .chromium }
            // Arc has a sidebar beside its Chromium's folder.
            let data = kind == .arc ? folder.appendingPathComponent("User Data", isDirectory: true) : folder
            return ImportSource(id: b.id, name: b.name, bundleID: "", kind: kind, dataDir: data,
                                keychainService: b.keyring.map { "\($0) Safe Storage" }, keychainAccount: b.keyring == nil ? nil : account(b, data), ownFolder: folder)
        } + [ImportSource(id: ImportSourceList.bookmarksFile, name: "Bookmarks File", bundleID: "", kind: .bookmarksFile, dataDir: URL(fileURLWithPath: home, isDirectory: true))]
    }()
}

/// FaviconCache's own part: an icon's bytes as the PNG they are; another format waits for the page itself.
enum FaviconCache {
    static func png(_ data: Data, side: Int = 64) -> Data? { data.starts(with: [0x89, 0x50, 0x4E, 0x47]) ? data : nil }
    static func png(_ image: NSImage, side: CGFloat = 64) -> Data? { image.data }
    /// The Mac's names in Favicons/.
    static func fileName(_ key: String) -> String { key.map { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" ? String($0) : "_" }.joined() + ".png" }
}

/// Extensions come from the Chrome Web Store here.
struct ImportableExtension {}
enum ExtensionImporter {
    static func extensions(inUserData: URL) -> [ImportableExtension] { [] }
}

/// A command's end (Safari's export, unpacked with a tool only the Mac has).
struct ProcessExit {
    private let process: Process
    init(_ process: Process) { self.process = process }
    func wait() { process.waitUntilExit() }
}

/// Dia is on the Mac alone.
enum DiaSidebar {
    static func databases(userData: URL) -> [URL] { [] }
    static func spaces(userData: URL, rootKey: Data) -> [ImportedSpace] { [] }
}
#endif
