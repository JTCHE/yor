#if !canImport(Darwin)
import CraCore
import CraEngine
import Foundation

// What the Mac's ad blocking (BlockLists, FilterPageScripts and PageStyle, unchanged) uses of the rest of the app.

/// The files that come with Cra, beside this library (scripts/assemble-desktop-linux.sh). The process is Chromium, so
/// Foundation's own Bundle.main is its folder. CRA_RESOURCES: the tests' place.
struct Bundle: Sendable {
    static let main = Bundle()
    var infoDictionary: [String: Any]? { nil }
    var bundleIdentifier: String? { nil }

    private static let folder: String = {
        if let set = ProcessInfo.processInfo.environment["CRA_RESOURCES"], !set.isEmpty { return set }
        #if os(Windows)
        return WindowsModule.path(of: "YorShell.dll").map { URL(fileURLWithPath: $0).deletingLastPathComponent().path } ?? "."
        #else
        // Glibc's module leaves dladdr out.
        let maps = (try? String(contentsOfFile: "/proc/self/maps", encoding: .utf8)) ?? ""
        let name = maps.split(separator: "\n").first { $0.hasSuffix("/libYorShell.so") }.flatMap { line in line.firstIndex(of: "/").map { String(line[$0...]) } }
        return name.map { URL(fileURLWithPath: $0).deletingLastPathComponent().path } ?? "."
        #endif
    }()

    /// Where live-folder-plugins is, as LiveFolderPluginPackage writes its own folder.
    var resourceURL: URL? { URL(fileURLWithPath: Self.folder, isDirectory: true).resolvingSymlinksInPath().standardizedFileURL }
    /// The Mac's plugin host is beside its program; here PluginEngine.swift runs the plugins, with no program of its own.
    var executableURL: URL? { resourceURL?.appendingPathComponent("chrome") }

    func path(forResource name: String, ofType type: String, inDirectory directory: String) -> String? {
        let path = "\(Self.folder)/\(directory)/\(name).\(type)"
        return FileManager.default.fileExists(atPath: path) ? path : nil
    }
    func url(forResource name: String, withExtension type: String, subdirectory: String) -> URL? {
        path(forResource: name, ofType: type, inDirectory: subdirectory).map(URL.init(fileURLWithPath:))
    }
}

/// The network rules in Chromium's own request pipeline. The Mac's helper extension reads them from a program that watches
/// their file; here the bridge (blocking.cc) gives them to the engine itself, and says when they are in.
enum ChromiumFilterLists {
    static var directory: URL {
        let folder = AppPaths.supportDir.appendingPathComponent("NetworkFilters", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
    static let available = true
    @MainActor static var onDeferredBrowserWake: (() -> Void)?

    private struct Snapshot: Encodable {
        let rules: [DesktopNetworkRules.Rule]
        let siteExceptions: [DesktopNetworkRules.Rule]
    }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var last = ""

    static func publish(_ rules: [DesktopNetworkRules.Rule], siteExceptions: [DesktopNetworkRules.Rule] = []) throws -> String {
        let revision = UUID(), file = directory.appendingPathComponent("rules.json")
        lock.lock()
        defer { lock.unlock() }
        try JSONEncoder().encode(Snapshot(rules: rules, siteExceptions: siteExceptions)).write(to: file, options: .atomic)
        last = revision.uuidString
        CraEngineRuntime.orders?("networkRules", file.path, revision, nil)
        let paused = Set(siteExceptions.flatMap { $0.condition.requestDomains ?? [] }).sorted()
        let handler = Bundle.main.path(forResource: "adshield", ofType: "js", inDirectory: "blocklist/chromium").flatMap { try? String(contentsOfFile: $0, encoding: .utf8) }
        let shield = LoaderShield(rules: rules, paused: paused).flatMap { shield in handler.map(shield.script) }
        PageProbes.tell(shield: shield ?? "")
        return last
    }

    static func isCurrent(_ revision: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return last == revision
    }

    /// From the engine. BlockLists looks for the file.
    static func answered(_ revision: UUID, applied: Bool) {
        try? Data(revision.uuidString.utf8).write(to: directory.appendingPathComponent(applied ? "applied" : "failed"), options: .atomic)
    }

    // The bridge needs no waking.
    @MainActor static func wakeForRevision(_ revision: String) -> Bool { true }
    @MainActor static func noteDefaultProfileSynced(_ revision: String) {}
    @MainActor static func clearSyncedRevisions() {}
    static func expectNetworkRules(_ expected: Bool) {}
}

/// Safari's engine, which only the Mac has.
@MainActor
final class WebKitContentBlocking {
    static let shared = WebKitContentBlocking()
    func scriptsChanged() {}
    /// No page of its engine is ever open, so nothing is compiled for one.
    let isActivated = false
    func set(networkRules: [DesktopNetworkRules.Rule]) {}
    func setDeferredNetworkRules(hasBlocks: Bool, provide: @escaping (@escaping @MainActor ([DesktopNetworkRules.Rule]) -> Void) -> Void) {}
}
final class WebKitBrowser: CraBrowser {}
final class NativePage: CraBrowser {}
/// Its one use here: the name a page's profile has in a file.
enum WebKitStores {
    static func profileKey(_ path: String?) -> String { path.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "Default" }
}
enum PageEngines {
    @MainActor static func engine(of browser: CraBrowser) -> PageEngine { .chromium }
    @MainActor static func engine(for url: String, tab: UUID?) -> PageEngine { .chromium }
    @MainActor static func handoffTarget(from browser: CraBrowser, to url: String, method: String, tab: UUID?) -> PageEngine? { nil }
}

/// Cra's own page scripts (videos, protected media) aren't here yet.
enum PageScript {
    static let world = "cra"
    static let mainWorld = "", isolatedWorld = ""
}

@MainActor
enum BrowserManager {
    static var boostFor: ((_ url: String, _ engineTints: Bool) -> (css: String, js: String, tint: String?)?)?
    static var boostSizeFor: ((_ url: String) -> Double?)?
    static func jsonObjectString(_ object: [String: Any]) -> String {
        String(decoding: (try? JSONSerialization.data(withJSONObject: object)) ?? Data("{}".utf8), as: UTF8.self)
    }
    static func jsonString(_ s: String) -> String {
        String(decoding: (try? JSONSerialization.data(withJSONObject: [s])) ?? Data("[\"\"]".utf8), as: UTF8.self).dropFirst().dropLast().description
    }
    /// Here an answer is the text itself.
    static func stringResult(_ result: String?) -> String? { result }
}
#endif
