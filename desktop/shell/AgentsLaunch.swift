#if !canImport(Darwin)
import CraCore
import Foundation
#if os(Windows)
import WinSDK
#else
import Glibc
#endif

// yor-mcp, the program agents start (desktop/mcp/yor_mcp.c): it loads this library, and speaks for the agent to the Yor that runs
// (Services/MCPConnection.swift, as the Mac's `Cra --mcp` and `Cra --cli`).

/// The browser itself, from a program beside this library.
enum BrowserProgram {
    #if os(Windows)
    static let names = ["yor.exe", "chrome.exe"]
    #else
    static let names = ["yor", "yor-browser", "chrome"]
    #endif
    static var url: URL? {
        // The file the person has, not where it is mounted now.
        if let image = ProcessInfo.processInfo.environment["APPIMAGE"], !image.isEmpty { return URL(fileURLWithPath: image) }
        guard let folder = Bundle.main.resourceURL?.deletingLastPathComponent() else { return nil }
        return names.map { folder.appendingPathComponent($0) }.first {
            var isFolder: ObjCBool = false
            return FileManager.default.fileExists(atPath: $0.path, isDirectory: &isFolder) && !isFolder.boolValue
        }
    }
    /// Whether one runs on the data folder `folder`: Chromium's own mark for its folder there.
    static func runs(on folder: URL) -> Bool {
        let profile = folder.appendingPathComponent("Chromium", isDirectory: true)
        #if os(Windows)
        return FileManager.default.fileExists(atPath: profile.appendingPathComponent("lockfile").path)
        #else
        guard let lock = try? FileManager.default.destinationOfSymbolicLink(atPath: profile.appendingPathComponent("SingletonLock").path),
              let pid = MCPProcessChain.lockHolder(lock) else { return false }
        return kill(pid, 0) == 0 || errno == EPERM
        #endif
    }
}

extension MCPConnection {
    /// Whether an agent let in for one run is let in here, and which copies run (the Mac's asks its running apps).
    struct AppContext {
        let bundle: URL
        let folder: String?
        let copies: MCPAgentLaunch.Copies
        let agentsOn: Bool
    }

    static func appContext(socketPath path: String, environment: [String: String] = ProcessInfo.processInfo.environment) -> AppContext? {
        guard let program = BrowserProgram.url else { return nil }
        let folder = MCPAgentLaunch.dataFolder(socketPath: path, defaultFolder: AppPaths.defaultSupportDir.path, environment: environment)
        let data = folder.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? AppPaths.defaultSupportDir
        return AppContext(bundle: program, folder: folder, copies: BrowserProgram.runs(on: data) ? .thisFolder : .none, agentsOn: AgentsSwitch.isOn(in: data))
    }

    /// The browser, its window put away, on `dataFolder`. It outlives this program and has nothing of its: agents speak over
    /// this one's output.
    static func openCraHidden(bundle: URL, dataFolder: String?, newCopy: Bool) -> Bool {
        var environment = ProcessInfo.processInfo.environment
        environment[MCPAgentLaunch.environmentKey] = "1"
        if let dataFolder { environment["CRA_DATA_DIR"] = dataFolder }
        return start(bundle, [], environment: environment, hidden: true)
    }

    /// `yor open`: the browser itself gets the addresses, and the one that already runs on this data folder takes them from it.
    static func openInCra(_ urls: [URL], socketPath: String, environment: [String: String] = ProcessInfo.processInfo.environment)
        -> (error: String?, exit: MCPCommandLine.Exit) {
        guard let context = appContext(socketPath: socketPath, environment: environment) else {
            return ("Yor couldn't locate its program to open the requested target.", .unreachable)
        }
        var environment = MCPAgentLaunch.relaunchEnvironment(environment)
        if let folder = context.folder { environment["CRA_DATA_DIR"] = folder }
        guard start(context.bundle, urls.map(\.absoluteString), environment: environment, hidden: false) else {
            return ("Yor couldn't open the requested target.", .failed)
        }
        return (nil, .ok)
    }

    /// `addresses` hold no space or quote.
    private static func start(_ program: URL, _ addresses: [String], environment: [String: String], hidden: Bool) -> Bool {
        #if os(Windows)
        let block = environment.sorted { $0.key.uppercased() < $1.key.uppercased() }.flatMap { Array("\($0.key)=\($0.value)".utf16) + [0] } + [0]
        var line = Array((["\"\(program.path.replacingOccurrences(of: "/", with: "\\"))\""] + addresses.map { "\"\($0)\"" }).joined(separator: " ").utf16) + [0], start = STARTUPINFOW(), made = PROCESS_INFORMATION()
        var held = block
        start.cb = DWORD(MemoryLayout<STARTUPINFOW>.size)
        if hidden {
            start.dwFlags = DWORD(STARTF_USESHOWWINDOW)
            start.wShowWindow = WORD(SW_SHOWMINNOACTIVE)
        }
        let flags = DWORD(CREATE_NEW_PROCESS_GROUP) | DWORD(DETACHED_PROCESS) | DWORD(CREATE_UNICODE_ENVIRONMENT)
        // Out of the job an agent may keep its programs in, when that lets one go.
        for extra in [DWORD(CREATE_BREAKAWAY_FROM_JOB), 0] {
            guard held.withUnsafeMutableBytes({ CreateProcessW(nil, &line, nil, nil, false, flags | extra, $0.baseAddress, nil, &start, &made) }) else { continue }
            CloseHandle(made.hThread)
            CloseHandle(made.hProcess)
            return true
        }
        return false
        #else
        // Its own libraries are found from where it is.
        var actions = posix_spawn_file_actions_t(), attributes = posix_spawnattr_t(), pid: pid_t = 0
        posix_spawn_file_actions_init(&actions)
        posix_spawnattr_init(&attributes)
        defer {
            posix_spawn_file_actions_destroy(&actions)
            posix_spawnattr_destroy(&attributes)
        }
        for (fd, how) in [(STDIN_FILENO, O_RDONLY), (STDOUT_FILENO, O_WRONLY), (STDERR_FILENO, O_WRONLY)] { posix_spawn_file_actions_addopen(&actions, fd, "/dev/null", how, 0) }
        posix_spawnattr_setflags(&attributes, Int16(0x80))  // POSIX_SPAWN_SETSID: not of the agent's terminal
        var words: [UnsafeMutablePointer<CChar>?] = ([program.path] + addresses).map { strdup($0) } + [nil]
        var variables: [UnsafeMutablePointer<CChar>?] = environment.map { strdup("\($0.key)=\($0.value)") } + [nil]
        defer { (words + variables).forEach { free($0) } }
        return posix_spawn(&pid, program.path, &actions, &attributes, &words, &variables) == 0
        #endif
    }
}

/// yor-mcp's whole run: `--mcp <socket>` for an agent's MCP server, `--cli …` for a command. It never comes back.
@_cdecl("cra_shell_agent")
public func craShellAgent(_ count: Int32, _ words: UnsafePointer<UnsafePointer<CChar>?>) -> Int32 {
    let words = (0..<Int(count)).compactMap { words[$0].map { String(cString: $0) } }
    MCPBrand.name = "Yor"
    #if os(Windows)
    // Every byte as it is: "\r\n" would come out of each line's end.
    for fd in [STDIN_FILENO, STDOUT_FILENO, STDERR_FILENO] { _ = _setmode(fd, _O_BINARY) }
    #endif
    let first = words.dropFirst().first
    if first == "--mcp" {
        switch MCPCommandLine.bridgeLaunch(arguments: words) {
        case .connect(let path, let replOnly): MCPConnection.bridge(path: path, replOnly: replOnly)
        case .usage: return complain("Usage: yor-mcp --mcp <socket-path>")
        case .notBridge: break
        }
    }
    if first == "--cli" {
        MCPConnection.command(Array(words.dropFirst(2)), path: AppPaths.file("mcp.sock").path, readOnlyPath: { AppPaths.readOnlyFile("mcp.sock").path })
    }
    return complain("Usage: yor-mcp --mcp <socket-path>\n       yor-mcp --cli <command>")
}

private func complain(_ text: String) -> Int32 {
    FileHandle.standardError.write(Data((MCPBrand.words(text) + "\n").utf8))
    return 2
}
#endif

#if !canImport(Darwin)
extension Bundle {
    /// What agents and the shell's `yor` command run: the helper, or the AppImage itself, whose own folder is only there while it runs.
    var executablePath: String? {
        if let image = ProcessInfo.processInfo.environment["APPIMAGE"], !image.isEmpty { return image }
        #if os(Windows)
        return AgentHelper.url?.path.replacingOccurrences(of: "/", with: "\\")
        #else
        return AgentHelper.url?.path
        #endif
    }
    var bundleURL: URL { resourceURL ?? URL(fileURLWithPath: "/") }
    /// The version its package has (scripts/package-linux.sh).
    func object(forInfoDictionaryKey key: String) -> Any? {
        guard key == "CFBundleShortVersionString", let file = resourceURL?.appendingPathComponent("version") else { return nil }
        return (try? String(contentsOf: file, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
#endif
