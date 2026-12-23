import Foundation
import Testing
@testable import CraCore

/// Agents on Windows and Linux: the words, their settings' places, the command, pictures and the settings page.
@Suite(.serialized) struct MCPDesktopTests {
    private func asYor<T>(_ body: () throws -> T) rethrows -> T {
        // For this test alone: the suites beside it read Cra's own words.
        try MCPBrand.$here.withValue("Yor", operation: body)
    }

    @Test func agentsAreToldOfYor() {
        asYor {
            #expect(MCPBrand.words("Cra asks, Cra's way: `cra tools` in ~/.local/bin/cra.") == "Yor asks, Yor's way: `yor tools` in ~/.local/bin/yor.")
            #expect(MCPBrand.words("Crab, crate, democracy, _cra/close, cra://x and /Library/Cra/mcp.sock") == "Crab, crate, democracy, _cra/close, cra://x and /Library/Cra/mcp.sock")
            #expect(MCPBrand.words(in: ["a": ["Cra", 1], "cra": true]) as? NSDictionary == ["a": ["Yor", 1], "cra": true])
            #expect(MCPBrand.command(dev: false) == "yor")
        }
        #expect(MCPBrand.words("Cra asks") == "Cra asks")
    }

    @Test func noToolStillSaysCra() throws {
        try asYor {
            let said = String(decoding: try JSONSerialization.data(withJSONObject: MCPBrand.words(in: MCPProtocol.tools)), as: UTF8.self)
            #expect(said.range(of: #"\bCra\b|\bMac\b|macOS|Safari|⌘"#, options: .regularExpression) == nil)
            #expect(MCPAgentPresence.activity(agent: "Codex", tool: "page_press", arguments: ["key": "k", "modifiers": "Control+Shift"], target: nil, site: nil) == "Codex is pressing Ctrl+Shift+K")
            #expect((MCPError.content("Cra can't", code: .failed)["content"] as? [[String: String]])?.first?["text"] == "Yor can't")
            // What a tool brings back is a page's, and stays as it is.
            #expect((MCPProtocol.content("Cra on a page")["content"] as? [[String: String]])?.first?["text"] == "Cra on a page")
        }
        #expect(MCPProtocol.tools.count > 20)
    }

    @Test func eachSystemKeepsTheAgentsSettingsInItsOwnPlace() throws {
        func files(_ id: String, _ system: MCPAgentSetup.System) throws -> [String] { try #require(MCPAgentSetup.agents(on: system).first { $0.id == id }).files.map(\.path) }
        #expect(try files("claude-cowork", .linux) == [".config/Claude/claude_desktop_config.json"])
        #expect(try files("claude-cowork", .windows) == ["AppData/Roaming/Claude/claude_desktop_config.json",
                                                         "AppData/Local/Packages/Claude_pzs8sxrjxfjjc/LocalCache/Roaming/Claude/claude_desktop_config.json"])
        #expect(try files("vscode", .linux) == [".config/Code/User/mcp.json"])
        #expect(try files("vscode", .windows) == ["AppData/Roaming/Code/User/mcp.json"])
        #expect(try files("vscode", .mac) == ["Library/Application Support/Code/User/mcp.json"])
        for system in [MCPAgentSetup.System.linux, .windows] {
            let agents = MCPAgentSetup.agents(on: system)
            #expect(try files("claude-code", system) == [".claude.json"])
            #expect(try files("codex", system) == [".codex/config.toml"])
            #expect(agents.filter(\.popular).count == 6)
            #expect(!agents.contains { $0.id == "conductor" })
            #expect(!agents.flatMap { $0.files.map(\.path) + $0.markers }.contains { $0.contains("Library/") })
        }
        #expect(MCPAgentSetup.agents(on: .linux).first { $0.id == "vscode" }?.markers == [".config/Code"])
    }

    @Test func aWindowsPathIsWrittenAsEachFileWantsIt() throws {
        let yor = MCPServerEntry(name: "yor", command: #"C:\Users\me\AppData\Local\Yor\yor\yor-mcp.exe"#, args: ["--mcp", "C:/Users/me/AppData/Local/Cra/mcp.sock"])
        for format in [MCPConfigFormat.json(key: "mcpServers", stdioType: true), .codexTOML] {
            let written = try MCPAgentSetup.adding(yor, to: nil, format: format)
            #expect(String(decoding: written, as: UTF8.self).contains(#"C:\\Users\\me"#))
            #expect(MCPAgentSetup.state(of: yor, in: written, format: format) == .current)
        }
    }

    @Test func windowsRunsTheCommandFromAFileOfItsOwnKind() {
        asYor {
            let program = #"C:\100%\yor-mcp.exe"#, script = MCPCommandLineInstall.script(executable: program, windows: true)
            #expect(script.contains(#""C:\100%%\yor-mcp.exe" --cli %*"#))
            #expect(MCPCommandLineInstall.fileName(command: "yor", windows: true) == "yor.cmd")
            #expect(MCPCommandLineInstall.target(of: Data(script.utf8)) == program)
            #expect(MCPCommandLineInstall.scriptState(Data(script.utf8), executable: program, windows: true) == .current)
            #expect(MCPCommandLineInstall.scriptState(Data(script.utf8), executable: #"D:\yor-mcp.exe"#, windows: true) == .outdated)
            #expect(MCPCommandLineInstall.scriptState(Data("@echo off".utf8), executable: program, windows: true) == .unreadable)
            // The Mac's kind, under this name.
            let other = MCPCommandLineInstall.script(executable: "/opt/it's/yor-mcp", windows: false)
            #expect(other.hasPrefix("#!/bin/sh\n# Written by Yor"))
            #expect(MCPCommandLineInstall.target(of: Data(other.utf8)) == "/opt/it's/yor-mcp")
        }
    }

    @Test func aPictureIsCutByPartsOfItself() throws {
        let part = try #require(MCPPictureOrder(size: nil, format: .png, crop: CGRect(x: 100, y: 50, width: 200, height: 1000), viewport: CGSize(width: 400, height: 200)))
        #expect(part.crop == [0.25, 0.25, 0.5, 0.75])
        #expect(part.png && part.width == nil)
        let whole = try #require(MCPPictureOrder(size: CGSize(width: 640, height: 400), format: .jpeg, crop: nil, viewport: nil))
        #expect([whole.width, whole.height, whole.quality] == [640, 400, 75])
        #expect(whole.crop == nil && !whole.png)
        #expect(MCPPictureOrder(size: .zero, format: .png, crop: nil, viewport: nil) == nil)
        #expect(MCPPictureOrder(size: nil, format: .png, crop: CGRect(x: 500, y: 0, width: 10, height: 10), viewport: CGSize(width: 400, height: 200)) == nil)
    }

    @Test func theSettingsHaveARowForEachChoice() throws {
        let start = MCPSettings()
        #expect(DesktopAgents.sections(start, on: false).flatMap(\.rows).isEmpty)
        let rows = DesktopAgents.sections(start, on: true).flatMap(\.rows)
        // Off until the person turns them on.
        #expect(rows.filter { $0.options == nil }.allSatisfy { $0.value == "off" })
        #expect(rows.map(\.id) == ["agentScripts", "agentHistory", "agentApproval", "agentLinger", "agentGlow", "agentShowsWork", "agentPillPerPage", "agentCard", "agentMark"])
        for row in rows {
            #expect(DesktopAgents.has(row.id))
            for value in row.options?.map(\.value) ?? ["on", "off"] {
                let set = try #require(DesktopAgents.setting(row.id, to: value, in: start))
                #expect(DesktopAgents.sections(set, on: true).flatMap(\.rows).first { $0.id == row.id }?.value == value)
            }
        }
        let shows = try #require(DesktopAgents.setting("agentShowsWork", to: "on", in: start))
        #expect(DesktopAgents.sections(shows, on: true).flatMap(\.rows).contains { $0.id == "agentShowsWorkBehind" })
        #expect(DesktopAgents.setting("agentScripts", to: "yes", in: start) == nil)
        #expect(DesktopAgents.setting("agentLinger", to: "7", in: start) == nil)
        #expect(DesktopAgents.setting("tabHeight", to: "on", in: start) == nil && !DesktopAgents.has("tabHeight"))
        #expect(DesktopSettings.tabs().contains { $0.first == .agents })
    }

    @Test func theProfilesLineNamesThem() {
        let work = UUID(), ids: [UUID?] = [nil, work]
        func name(_ id: UUID?) -> String { id == nil ? "Default" : "Work" }
        var access = MCPProfileAccess()
        #expect(DesktopAgents.profiles(access, ids: ids, name: name) == "All profiles")
        #expect(DesktopAgents.profilesNote(access, ids: ids) == nil)
        access.setAll(false, profiles: [work])
        access.set(nil, allowed: false)
        #expect(DesktopAgents.profiles(access, ids: ids, name: name) == "Work")
        #expect(DesktopAgents.profilesNote(access, ids: ids) != nil)
        access.set(work, allowed: false)
        #expect(DesktopAgents.profiles(access, ids: ids, name: name) == "No profiles")
    }

    @Test func aTabAnAgentWorksInIsUsed() {
        var sleep = DesktopTabSleep()
        let tab = UUID(), other = UUID(), now = Date()
        sleep.loaded(tab, url: "https://example.com", now: now)
        _ = sleep.shows([other], now: now)
        let awake = sleep.touched(tab, now: now)
        let slept = sleep.slept(tab, true, now: now)
        let woken = sleep.touched(tab, now: now)
        let none = sleep.touched(UUID(), now: now)
        #expect([awake, slept, woken, none] == [false, true, true, false])
        #expect(!sleep.isAsleep(tab))
    }
}
