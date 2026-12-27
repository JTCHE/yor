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
            let folder = URL(fileURLWithPath: b.folder(exists: { FileManager.default.fileExists(atPath: $0) },
                                                       list: { (try? FileManager.default.contentsOfDirectory(atPath: $0)) ?? [] }), isDirectory: true)
            let kind: Kind = switch b.id { case "arc": .arc; case "firefox": .firefox; case "zen": .zen; default: .chromium }
            // Arc has a sidebar beside its Chromium's folder.
            let data = kind == .arc ? folder.appendingPathComponent("User Data", isDirectory: true) : folder
            return ImportSource(id: b.id, name: b.name, bundleID: "", kind: kind, dataDir: data,
                                keychainService: b.keyring.map { "\($0) Safe Storage" }, keychainAccount: b.keyring == nil ? nil : account(b, data), ownFolder: folder)
        } + [
            // A bookmarks file to the Mac's code, which has no such source: a file to read, and nothing on the disk.
            ImportSource(id: ImportSourceList.arcFile, name: "Arc Data Export", bundleID: "", kind: .bookmarksFile, dataDir: URL(fileURLWithPath: home, isDirectory: true)),
            ImportSource(id: ImportSourceList.bookmarksFile, name: L10n.tr("Bookmarks File"), bundleID: "", kind: .bookmarksFile, dataDir: URL(fileURLWithPath: home, isDirectory: true)),
        ]
    }()

    static var arcFolder: URL? { allCases.first { $0.kind == .arc }?.ownFolder }
}

extension ArcDataFile {
    /// Its spaces for the sidebar, each a new one beside those there are. A tab goes by its site's name until it is opened.
    static func plan(_ text: String, source: String) throws -> ImportPlan {
        func tabs(_ all: [String]) -> [ImportedItem] { all.map { ImportedItem(url: $0) } }
        func folder(_ it: Folder) -> ImportedItem {
            ImportedItem(customTitle: it.title, pageTitle: it.title, isFolder: true, children: tabs(it.tabs) + it.folders.map(folder))
        }
        var plan = ImportPlan(source: source)
        // No emoji: a dot, as a space without an icon has in Arc.
        plan.spaces = try spaces(in: text).map { ImportedSpace(title: $0.title, emoji: "", theme: nil, pinned: tabs($0.tabs) + $0.folders.map(folder), skipped: $0.skipped) }
        return plan
    }
}

/// FaviconCache's own part: an icon's bytes as another browser had them, in a format the engine draws to a PNG as it takes them
/// (page_icons.h). Firefox and Zen keep many a site's as SVG.
enum FaviconCache {
    static func png(_ data: Data, side: Int = 64) -> Data? { data.count <= 1 << 20 && SiteIcon.mediaType(of: data) != nil ? data : nil }
    static func png(_ image: NSImage, side: CGFloat = 64) -> Data? { image.data }
    /// The Mac's names in Favicons/.
    static func fileName(_ key: String) -> String { key.map { $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" ? String($0) : "_" }.joined() + ".png" }
}

/// Extensions come from the Chrome Web Store here.
typealias ImportableExtension = StoreExtension
enum ExtensionImporter {
    static func extensions(inUserData folder: URL) -> [ImportableExtension] {
        var all: [ImportableExtension] = []
        for profile in ChromiumImporter.profiles(userData: folder) {
            let found = StoreExtensions.installed(preferences: ["Preferences", "Secure Preferences"].compactMap { try? Data(contentsOf: profile.dir.appendingPathComponent($0)) }) {
                try? Data(contentsOf: profile.dir.appendingPathComponent("Extensions/\($0)"))
            }
            all += found.filter { one in !all.contains { $0.id == one.id } }
        }
        return all
    }
}

/// A command's end (Safari's export, unpacked with a tool only the Mac has).
struct ProcessExit {
    private let process: Process
    init(_ process: Process) { self.process = process }
    func wait() { process.waitUntilExit() }
}

/// The Mac's Dia: its sidebar is encrypted, and how Windows' keeps the key is not known. There it is read as the Chromium it is.
enum DiaSidebar {
    static func databases(userData: URL) -> [URL] { [] }
    static func spaces(userData: URL, rootKey: Data) -> [ImportedSpace] { [] }
}
#endif
