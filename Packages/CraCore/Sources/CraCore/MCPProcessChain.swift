import Foundation

/// Which program is behind a connection to the agents' server on Windows and Linux, from the processes above it. The Mac has
/// code signatures for this (MCPPeer.swift); here a program is known by where it is.
public enum MCPProcessChain {
    public struct Process: Equatable, Sendable {
        public var id: Int32
        public var parent: Int32
        /// When it started: a number used again is another process.
        public var start: String
        /// Its program; nil when the system won't say.
        public var path: String?
        public var arguments: [String]
        public init(id: Int32, parent: Int32, start: String, path: String?, arguments: [String] = []) {
            (self.id, self.parent, self.start, self.path, self.arguments) = (id, parent, start, path, arguments)
        }
    }

    /// The program that asks.
    public struct Launcher: Equatable, Sendable {
        /// MCPAgents.signer's.
        public var signer: String
        /// The app it runs in, or "".
        public var via: String
        public var path: String
        /// This run of it.
        public var run: String
        /// The nearest agent above, for the pill.
        public var agent: String?
    }

    /// What the program at the other end is.
    public enum Direct: Equatable, Sendable {
        /// Yor's own helper: what started it is the agent.
        case bridge
        /// It has the helper's name and isn't it.
        case impostor
        case other
    }
    public static func direct(path: String, isOwnFile: Bool, helper: String) -> Direct {
        if isOwnFile { return .bridge }
        return name(path) == name(helper) ? .impostor : .other
    }

    /// Nil: it can't be told, so it isn't let in.
    public static func launcher(of peer: Int32, direct: (String) -> Direct, process: (Int32) -> Process?) -> Launcher? {
        guard let first = process(peer), let path = first.path else { return nil }
        var at = first, shells: [MCPCommandLine.Process] = []
        switch direct(path) {
        case .impostor: return nil
        case .other: break
        case .bridge:
            guard first.parent > 1, let above = older(than: first, process) else { return nil }
            at = above
            // A shell between them isn't the agent: allowing it would let in every program that starts one.
            for _ in 0..<8 {
                guard let shell = at.path, isShell(shell), let above = older(than: at, process) else { break }
                shells.append(plain(shell, at.arguments))
                at = above
            }
        }
        guard let program = at.path, !program.isEmpty else { return nil }
        var above = [at]
        while above.count < 12 - shells.count, let next = older(than: above[above.count - 1], process) { above.append(next) }
        // The two that count are still the same runs.
        guard process(first.id) == first, process(at.id) == at else { return nil }
        let chain = shells + above.compactMap { p in p.path.map { plain($0, p.arguments) } }
        return Launcher(signer: "path:" + clean(program), via: above.lazy.compactMap { $0.path.flatMap(app) }.first ?? "", path: clean(program),
                        run: "\(at.id):\(at.start)", agent: MCPCommandLine.agentName(chain))
    }

    /// What started it, while that still runs: Windows leaves the number of one that ended, which another may have by now.
    private static func older(than child: Process, _ process: (Int32) -> Process?) -> Process? {
        guard child.parent > 1, child.parent != child.id, let parent = process(child.parent) else { return nil }
        guard let mine = UInt64(child.start), let its = UInt64(parent.start), its > mine else { return parent }
        return nil
    }

    /// As MCPCommandLine.agentName reads a program.
    private static func plain(_ path: String, _ arguments: [String]) -> MCPCommandLine.Process {
        func short(_ path: String) -> String { path.lowercased().hasSuffix(".exe") ? String(path.dropLast(4)) : path }
        return .init(path: short(clean(path)), arguments: arguments.map { short(clean($0)) })
    }

    private static func name(_ path: String) -> String {
        let last = path.split(whereSeparator: { $0 == "/" || $0 == "\\" }).last.map(String.init) ?? ""
        return last.lowercased().hasSuffix(".exe") ? String(last.dropLast(4)).lowercased() : last
    }

    /// Shells between an agent and the helper it runs. Only those only an administrator can put there (MCPCommandLine.isShell): a
    /// program that calls itself bash is asked about.
    static let shells: Set<String> = ["sh", "bash", "zsh", "dash", "fish", "ksh", "tcsh", "csh", "cmd", "powershell", "pwsh", "env", "login", "busybox"]
    static let systemFolders = ["/bin/", "/usr/bin/", "/nix/store/", "/run/current-system/sw/bin/"]
    static let windowsFolders = [":/windows/system32/", ":/windows/syswow64/", ":/program files/powershell/", ":/program files/git/"]
    public static func isShell(_ path: String) -> Bool {
        let there = clean(path)
        guard shells.contains(name(there)), !there.contains("/../") else { return false }
        if there.hasPrefix("/") { return systemFolders.contains(where: there.hasPrefix) }
        return windowsFolders.contains { there.dropFirst().lowercased().hasPrefix($0) }
    }
    /// A Windows path with "/" between its names, as Foundation has it.
    static func clean(_ path: String) -> String { path.dropFirst().hasPrefix(":\\") ? path.replacingOccurrences(of: "\\", with: "/") : path }

    /// The apps agents run in, by their program's name.
    static let apps: [String: String] = [
        "code": "Visual Studio Code", "code-insiders": "Visual Studio Code Insiders", "codium": "VSCodium", "cursor": "Cursor", "windsurf": "Windsurf",
        "zed": "Zed", "zed-editor": "Zed", "claude-desktop": "Claude", "gnome-terminal-server": "GNOME Terminal", "ptyxis": "Ptyxis", "ptyxis-agent": "Ptyxis",
        "kgx": "GNOME Console", "konsole": "Konsole", "yakuake": "Yakuake", "xfce4-terminal": "Xfce Terminal", "tilix": "Tilix", "terminator": "Terminator",
        "kitty": "kitty", "alacritty": "Alacritty", "foot": "foot", "ghostty": "Ghostty", "wezterm-gui": "WezTerm", "xterm": "XTerm", "tmux": "tmux",
        "windowsterminal": "Windows Terminal", "lm-studio": "LM Studio",
    ]
    public static func app(_ path: String) -> String? { apps[name(path).lowercased()] }

    /// Windows' disk doesn't tell capitals apart.
    public static func same(_ a: String, _ b: String) -> Bool {
        let (a, b) = (clean(a), clean(b))
        return a.hasPrefix("/") ? a == b : a.lowercased() == b.lowercased()
    }

    /// Linux's /proc/<pid>/stat: the parent, and when it started, in ticks since the computer did. The name before them, in
    /// brackets, may have brackets and spaces of its own.
    public static func stat(_ text: String) -> (parent: Int32, start: String)? {
        guard let end = text.lastIndex(of: ")") else { return nil }
        let fields = text[text.index(after: end)...].split(separator: " ")
        guard fields.count > 19, let parent = Int32(fields[1]), UInt64(fields[19]) != nil else { return nil }
        return (parent, String(fields[19]))
    }
}

extension MCPProcessChain {
    /// The process Chromium's SingletonLock names: "computer-1234". The computer's own name may have a dash.
    public static func lockHolder(_ lock: String) -> Int32? {
        lock.lastIndex(of: "-").flatMap { Int32(lock[lock.index(after: $0)...]) }.flatMap { $0 > 0 ? $0 : nil }
    }
}
