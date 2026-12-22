import CraCore
import Foundation
import Testing

/// Who asks to use Yor on Windows and Linux, told from the processes above the connection.
struct MCPProcessChainTests {
    typealias P = MCPProcessChain.Process
    private func launcher(_ all: [P], of peer: Int32 = 10, bridge: String = "/opt/yor/yor/yor-mcp") -> MCPProcessChain.Launcher? {
        let table = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
        return MCPProcessChain.launcher(of: peer, direct: { MCPProcessChain.direct(path: $0, isOwnFile: MCPProcessChain.same($0, bridge), helper: "yor-mcp") }, process: { table[$0] })
    }
    private let bridge = P(id: 10, parent: 9, start: "900", path: "/opt/yor/yor/yor-mcp", arguments: ["yor-mcp", "--mcp", "/s"])

    @Test func theHelpersParentIsTheAgent() throws {
        let found = try #require(launcher([bridge, P(id: 9, parent: 5, start: "800", path: "/home/me/.local/bin/claude", arguments: ["claude"]),
                                           P(id: 5, parent: 4, start: "700", path: "/usr/bin/bash", arguments: ["bash"]), P(id: 4, parent: 1, start: "600", path: "/usr/bin/konsole")]))
        #expect(found.signer == "path:/home/me/.local/bin/claude")
        #expect(found.via == "Konsole")
        #expect(found.run == "9:800")
        #expect(found.agent == "Claude Code")
        #expect(MCPAgents.signer(for: MCPAgents.identity(clientName: "claude-code", signer: found.signer)) == .path("/home/me/.local/bin/claude"))
    }

    @Test func aSystemShellBetweenThemIsNotTheAgent() throws {
        let node = P(id: 8, parent: 1, start: "700", path: "/usr/bin/node", arguments: ["node", "/usr/lib/node_modules/@openai/codex/bin/codex.js"])
        #expect(launcher([bridge, P(id: 9, parent: 8, start: "800", path: "/usr/bin/bash", arguments: ["bash", "-c", "yor"]), node])?.path == "/usr/bin/node")
        #expect(launcher([bridge, P(id: 9, parent: 8, start: "800", path: "/usr/bin/bash", arguments: ["bash", "-c", "yor"]), node])?.agent == "Codex")
        // A program of anyone's that calls itself bash is asked about itself.
        for fake in ["/home/me/bin/bash", "/usr/bin/../../home/me/bash", "/tmp/usr/bin/bash"] {
            #expect(launcher([bridge, P(id: 9, parent: 8, start: "800", path: fake), node])?.path == fake)
        }
    }

    @Test func aProgramThatConnectsByItselfSpeaksForItself() {
        #expect(launcher([P(id: 10, parent: 9, start: "900", path: "/tmp/odd"), P(id: 9, parent: 1, start: "800", path: "/home/me/.local/bin/claude")])?.path == "/tmp/odd")
        // One with the helper's name that isn't it could pass for the agent that started it.
        #expect(launcher([P(id: 10, parent: 9, start: "900", path: "/tmp/yor-mcp"), P(id: 9, parent: 1, start: "800", path: "/home/me/.local/bin/claude")]) == nil)
        #expect(launcher([P(id: 10, parent: 9, start: "900", path: "/tmp/yor-mcp (deleted)"), P(id: 9, parent: 1, start: "800", path: "/x/claude")])?.path == "/tmp/yor-mcp (deleted)")
    }

    @Test func whatCantBeToldIsNotLetIn() {
        #expect(launcher([]) == nil)
        #expect(launcher([P(id: 10, parent: 9, start: "900", path: nil)]) == nil)
        // Its parent has ended: the helper is init's.
        #expect(launcher([P(id: 10, parent: 1, start: "900", path: bridge.path)]) == nil)
        #expect(launcher([bridge]) == nil)
        #expect(launcher([bridge, P(id: 9, parent: 5, start: "800", path: nil)]) == nil)
        // Windows keeps the number of a parent that ended, and another program has it now.
        #expect(launcher([bridge, P(id: 9, parent: 5, start: "950", path: "/usr/bin/other")]) == nil)
    }

    @Test func aProcessThatChangesMeanwhileIsNotLetIn() {
        var asked = 0
        let found = MCPProcessChain.launcher(of: 10, direct: { _ in .other }) { id in
            guard id == 10 else { return nil }
            asked += 1
            return P(id: 10, parent: 1, start: "900", path: asked == 1 ? "/home/me/claude" : "/tmp/other")
        }
        #expect(found == nil)
    }

    @Test func windowsPathsAreReadAlike() throws {
        let helper = "C:/Users/me/AppData/Local/Yor/yor/yor-mcp.exe"
        let found = try #require(launcher([P(id: 10, parent: 9, start: "900", path: helper), P(id: 9, parent: 8, start: "800", path: "C:/Windows/System32/cmd.exe"),
                                           P(id: 8, parent: 7, start: "700", path: "C:/Users/me/.local/bin/claude.exe"), P(id: 7, parent: 2, start: "600", path: "C:/Program Files/WindowsApps/x/WindowsTerminal.exe")],
                                          bridge: #"c:\users\ME\AppData\Local\Yor\yor\yor-mcp.exe"#))
        #expect(found.path == "C:/Users/me/.local/bin/claude.exe")
        #expect(found.agent == "Claude Code")
        #expect(found.via == "Windows Terminal")
        #expect(MCPAgents.signer(for: "claude-code|" + found.signer) == .path("C:/Users/me/.local/bin/claude.exe"))
        #expect(MCPProcessChain.isShell(#"C:\Windows\System32\cmd.exe"#))
        #expect(!MCPProcessChain.isShell(#"C:\Users\me\cmd.exe"#))
    }

    @Test func linuxTellsAProcess() throws {
        let line = "4242 (a (b) c) S 17 4242 4242 0 -1 4194560 100 0 0 0 1 2 0 0 20 0 1 0 987654 1000 200"
        let read = try #require(MCPProcessChain.stat(line))
        #expect(read.parent == 17)
        #expect(read.start == "987654")
        #expect(MCPProcessChain.stat("4242 (x) S 17") == nil)
        #expect(MCPProcessChain.lockHolder("my-pc-1234") == 1234)
        #expect(MCPProcessChain.lockHolder("nothing") == nil)
        #expect(MCPProcessChain.lockHolder("pc-0") == nil)
    }
}
