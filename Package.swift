// swift-tools-version:5.10
import PackageDescription

// Cra builds on Chrome's own framework (docs/chromium-engine.md): CraEngine is only the bridge's header, implemented
// inside the framework, which CRA_ENGINE_FRAMEWORKS holds (vendor/engine from scripts/fetch-engine.sh by default,
// or the Cra.app/Contents/Frameworks of a scripts/build-chromium.sh build). Chrome's own helpers come with it.
let engineFrameworks = Context.environment["CRA_ENGINE_FRAMEWORKS"] ?? "\(Context.packageDirectory)/vendor/engine"

// Sparkle, the updater framework Arc ships, lives in vendor/sparkle (scripts/fetch-sparkle.sh);
// scripts/build.sh copies Sparkle.framework into Cra.app/Contents/Frameworks.
let sparkleRoot = "\(Context.packageDirectory)/vendor/sparkle"

let package = Package(
    name: "Cra",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Cra", targets: ["Cra"]),
        .executable(name: "CraPluginHost", targets: ["CraPluginHost"]),
        .executable(name: "CraPinchHelper", targets: ["CraPinchHelper"]),
        // Loaded by the Dock, not by Cra; scripts/build.sh wraps it in
        // Cra.app/Contents/PlugIns/CraDockTile.docktileplugin.
        .library(name: "CraDockTile", type: .dynamic, targets: ["CraDockTile"]),
    ],
    // Models and decisions that need no AppKit or engine, with tests that run without vendor/engine.
    dependencies: [.package(path: "Packages/CraCore")],
    targets: [
        .executableTarget(name: "CraPluginHost", path: "Sources/CraPluginHost",
                          linkerSettings: [.linkedFramework("JavaScriptCore")]),
        // Takes pinches over Picture in Picture while another app is in front; scripts/pinch-helper.sh wraps it in
        // Cra.app/Contents/Helpers/CraPinchHelper.app. It compiles its one file of CraCore through a symlink: linked
        // with all of CraCore it was 23 MB.
        .executableTarget(name: "CraPinchHelper", path: "Sources/CraPinchHelper"),
        // The bridge lives in Chrome's framework (engine/chromium/cra/bridge.mm); this target is its header.
        .target(
            name: "CraEngine",
            path: "Sources/CraEngine",
            exclude: ["CraContentBlocker.h"],
            sources: ["ChromiumEngine.m", "ChildWindowAttach.m", "ExceptionDiagnostics.m"],
            publicHeadersPath: "include",
            linkerSettings: [
                // Weak, as Sparkle below: `Cra --mcp`, the agents' stdio bridge (MCPConnection.bridge), needs neither, and an
                // agent that runs it inside its own sandbox may not map code from Cra.app; a strong link aborted it in dyld
                // before main (crash-mcp-bridge-sandboxed-launch). The browser itself always finds both in its bundle.
                .unsafeFlags(["-F", engineFrameworks, "-Xlinker", "-weak_framework", "-Xlinker", "Cra Framework"]),
                .linkedFramework("AppKit"),
            ]
        ),
        // Dock tile plug-in: keeps the icon picked in Settings after Cra quits.
        .target(
            name: "CraDockTile",
            path: "Sources/CraDockTile",
            linkerSettings: [.linkedFramework("AppKit")]
        ),
        // The browser itself: AppKit window, SwiftUI sidebar and command bar.
        .executableTarget(
            name: "Cra",
            dependencies: ["CraEngine", .product(name: "CraCore", package: "CraCore")],
            path: "Sources/Cra",
            swiftSettings: [.unsafeFlags(["-F", sparkleRoot]), .unsafeFlags(["-Onone"], .when(configuration: .debug))],
            linkerSettings: [.unsafeFlags(["-F", sparkleRoot, "-Xlinker", "-weak_framework", "-Xlinker", "Sparkle",
                                           "-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
    ],
    swiftLanguageVersions: [.v5],
    cxxLanguageStandard: .cxx20
)

#if os(Linux) || os(Windows)
// Windows and Linux (docs/windows-linux-plan.md): the app's own files that need no Apple framework, with the desktop
// shell's, in one library the engine loads through the C API in desktop/shell. The Mac app's targets need macOS.
let shared = ["App/CraCoreExports", "App/FeatureFlags", "Perf/Perf", 
              "Services/CraLog", "Services/EaselFolder", "Services/BundleDirectory", "Services/SettingsSyncService", "Services/CloudSyncMirror", "Services/CloudSyncTransport", "Services/Persistence", "Services/Scheduler",
              "Services/SidebarIntegrity", "Services/SidebarStore", "Services/SplitDropEdit", "App/KeyBindings",
              "Services/SuggestionEngine", "Services/SearchSuggestions", "Services/ChromiumHistory",
              "Services/BlockLists", "Services/BoostStore", "Services/BoostZoomStore", "Services/FilterPageScripts", "Services/PageStyle", "Services/SidebarExport",
              "Services/Import/Importers", "Services/Import/ImportTree", "Services/Import/BrowserSources", "Services/Import/ImportPlanLoader",
              "Services/Import/ChromiumImporter", "Services/Import/FirefoxImporter", "Services/Import/ZenImporter",
              "Services/Import/SafariImporter", "Services/Import/BookmarksFileImporter", "Services/Import/CredentialImport",
              "Services/Import/YabImporter", "Services/Import/ArdiaImporter", "Services/Import/PhiImporter", "Services/Import/CrestImporter",
              "Services/PageWatchService", "Services/PageWatchCommand", "Services/PageWatchNotifier", "Services/LiveFolderManager", "Services/LiveFolderPluginStore", "UI/Sidebar/LiveFolderViews",
              "Services/LiveCalendarClient", "Services/OutlookClient",
              "UI/CommandBar/CommandBarController",
              // The agents' server (desktop/shell/Agents*.swift has what it stands on here).
              "Services/MCPServer", "Services/MCPServer+Handoff", "Services/MCPPage", "Services/MCPInput", "Services/MCPTransfers", "Services/MCPClientChannel",
              "Services/MCPListener", "Services/MCPConnection", "Services/BrowserHeadersService", "Services/MCPAgentInstaller", "Services/MCPCommandLineSetup"]
// BundleDirectory holds its folders by POSIX descriptors: desktop/shell/WindowsBundleDirectory.swift is Windows'.
#if os(Windows)
let sharedHere = shared.filter { $0 != "Services/BundleDirectory" }
#else
let sharedHere = shared
#endif
package.products = [.library(name: "YorShell", type: .dynamic, targets: ["CraShell"]), .executable(name: "YorPluginHost", targets: ["YorPluginHost"])]
package.targets = [
    // Modules of Apple's and the engine's names, with the little the shared files use of them.
    .target(name: "AppKit", path: "desktop/stand-ins/AppKit"),
    .target(name: "SwiftUI", path: "desktop/stand-ins/SwiftUI"),
    .target(name: "CraEngine", path: "desktop/stand-ins/CraEngine"),
    .target(name: "CryptoKit", path: "desktop/stand-ins/CryptoKit"),
    .target(name: "IOKit", path: "desktop/stand-ins/IOKit"),
    // scripts/fetch-sqlite.sh. Hidden: Chromium has its own.
    .target(name: "SQLite3", path: "vendor/sqlite", cSettings: [.define("SQLITE_OMIT_LOAD_EXTENSION"), .define("SQLITE_THREADSAFE", to: "1"),
                                                                .unsafeFlags(["-fvisibility=hidden", "-w"])]),
    // scripts/fetch-quickjs.sh, and the one call the shell makes of it: live folder plugins (desktop/shell/PluginEngine.swift).
    .target(name: "QuickJS", path: "vendor/quickjs", cSettings: [.define("_GNU_SOURCE"), .unsafeFlags(["-fvisibility=hidden", "-w"])], linkerSettings: [.linkedLibrary("m", .when(platforms: [.linux]))]),
    .target(name: "PluginEngine", dependencies: ["QuickJS"], path: "desktop/plugin-engine", cSettings: [.define("_GNU_SOURCE"), .unsafeFlags(["-fvisibility=hidden"])]),
    // An installed plugin runs in this program, which gives up everything first (Linux).
    .executableTarget(name: "YorPluginHost", dependencies: ["PluginEngine"], path: "desktop/plugin-host"),
    // Checks an update before it is installed (docs/desktop-updates.md).
    .target(name: "Signature", path: "desktop/signature", exclude: ["tweetnacl.inc"], cSettings: [.unsafeFlags(["-fvisibility=hidden", "-w"])]),
    // Windows' prompt for the password, for a locked space.
    .target(name: "Unlock", path: "desktop/unlock", cSettings: [.unsafeFlags(["-fvisibility=hidden", "-w"])]),
    .target(name: "CraShell", dependencies: [.product(name: "CraCore", package: "CraCore"), "AppKit", "SwiftUI", "CraEngine", .product(name: "Compression", package: "CraCore"), "CryptoKit", "IOKit", "SQLite3", "PluginEngine", "Signature", "Unlock"], path: ".",
            exclude: ["Packages", "engine", "docs", "iOS", "resources", "scripts", "Tests", "brand", "boosts", "desktop/ui", "desktop/stand-ins", "desktop/plugin-engine", "desktop/plugin-host", "desktop/signature", "desktop/unlock", "vendor"],
            sources: sharedHere.map { "Sources/Cra/\($0).swift" } + ["desktop/shell"]),
]
// scripts/test-desktop-store.sh: the Mac's own store and sync tests, on the same files.
if Context.environment["CRA_STORE_TESTS"] != nil {
    let shell = package.targets.removeLast()
    package.products = [.executable(name: "StoreTests", targets: ["StoreTests"])]
    package.targets.append(.executableTarget(
        name: "StoreTests", dependencies: shell.dependencies, path: ".", exclude: shell.exclude.filter { $0 != "Tests" },
        sources: shell.sources! + ["Sources/Cra/App/AppComposition.swift", "desktop/tests/StoreTestSupport.swift", "build/store-tests/StoreTests.swift",
                                   "Tests/Support/ManualScheduler.swift", "Tests/Support/LegacyLiveFolderResults.swift"]))
}
#endif
