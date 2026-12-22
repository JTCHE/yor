#if !canImport(Darwin)
import AppKit
import CraCore
import Foundation

/// Settings ▸ AI ▸ Agents, while it is open (UI/Settings/AgentsPane.swift).
struct AgentSettingsState: Encodable {
    var on: Bool
    /// Why it couldn't listen, or what the last agent did.
    var failure: String?
    var line: String
    /// Those let in, each name once, and how many more.
    var names: [String]
    var more: Int
    struct Profile: Encodable { var id: UUID?; var name: String; var on: Bool; var colours: [String] }
    var allProfiles: Bool
    var profiles: [Profile]
    var profilesLine: String
    var profilesNote: String?
    struct Tile: Encodable {
        var id: String
        var name: String
        /// "current", "outdated", "unreadable", "absent"; and whether it is on this computer.
        var state: String
        var installed: Bool
        var word: String
        var tip: String
        var popular: Bool
        var icon: String?
    }
    var tiles: [Tile]
    var message: String?
    var failed: Bool
    struct Command: Encodable { var name: String; var word: String; var current: Bool; var message: String?; var failed: Bool }
    var command: Command
    struct Answered: Encodable { var id: String; var title: String; var detail: String; var tip: String?; var path: Bool }
    var answered: [Answered]
    var answeredNote: String?
}

extension Shell {
    var agentSettings: AgentSettingsState? {
        guard settingsPage == .agents else { return nil }
        _ = shared.agentTurns
        let server = MCPServer.shared, installer = MCPAgentInstaller.shared, access = server.profileAccess
        let ids: [UUID?] = [nil] + store.profiles.map(\.id), on = server.enabled
        let allowed = server.agents.filter(\.allowed), card = MCPAgents.cardNames(allowed)
        let line = !on ? L10n.tr("Pick your agent below and Cra turns this on.")
            : allowed.isEmpty && !server.approvesAgents ? L10n.tr("Pick your agent below, then ask it to do something in Cra.")
            : server.lastTool.isEmpty ? L10n.tr("Last tool: none yet") : L10n.tr("Last tool: \(server.lastTool)")
        return AgentSettingsState(
            on: on, failure: server.listening.failure.map { DesktopWords.onThisComputer($0) }, line: line, names: card.names, more: card.more, allProfiles: !access.isLimited,
            profiles: ids.map { id in
                .init(id: id, name: store.profileName(id), on: access.allows(id), colours: store.spaces(usingProfile: id).first { !store.isIncognito(space: $0.id) }?.theme.colors ?? [])
            },
            profilesLine: DesktopAgents.profiles(access, ids: ids, name: store.profileName), profilesNote: DesktopAgents.profilesNote(access, ids: ids),
            tiles: MCPAgentSetup.agents.map { agent in
                let state = installer.state(agent), installed = installer.isInstalled(agent), said = DesktopAgents.tile(agent.name, state, installed: installed)
                return .init(id: agent.id, name: agent.name, state: DesktopAgents.word(state), installed: installed, word: said.word, tip: said.tip, popular: agent.popular, icon: nil)
            },
            message: installer.message.isEmpty ? nil : MCPBrand.words(installer.message), failed: installer.messageIsError, command: commandState,
            answered: server.agents.map { agent in
                .init(id: agent.id, title: agent.via.isEmpty ? agent.name : L10n.tr("\(agent.name) in \(agent.via)"),
                      detail: [agent.allowed ? L10n.tr("Allowed") : L10n.tr("Not allowed"), MCPAgents.launcherDetail(for: agent) ?? ""].filter { !$0.isEmpty }.joined(separator: " · "),
                      tip: MCPAgents.tooltip(for: agent), path: agent.launcherPath != nil)
            },
            answeredNote: server.agents.isEmpty ? nil : server.approvesAgents ? L10n.tr("Forgetting an agent clears its saved answer.")
                : L10n.tr("An agent you forget asks again the next time it wants to use Cra."))
    }

    private var commandState: AgentSettingsState.Command {
        let state = MCPCommandLineSetup.state(), report = shared.agentCommandReport
        return .init(name: MCPCommandLineSetup.command, word: DesktopAgents.commandWord(state), current: state == .current, message: report.map { MCPBrand.words($0.message) }, failed: report?.ok == false)
    }

    /// What the page's own controls do; its switches and menus are rows like any other's (`set(agent:)`).
    func run(agentSettings command: ShellCommand) -> Bool {
        let server = MCPServer.shared, installer = MCPAgentInstaller.shared
        shared.agentTurns += 1
        func agent() -> MCPAgentApp? { MCPAgentSetup.agents.first { $0.id == command.name } }
        switch command.title {
        case "allow":
            guard let on = command.on else { return false }
            server.setEnabled(on)
        case "connect": if let agent = agent() { installer.connect(agent) }
        case "disconnect": if let agent = agent() { installer.remove(agent) }
        case "reveal": if let agent = agent() { installer.reveal(agent) }
        case "copyConfiguration":
            order("copy", text: server.configuration)
            toast(L10n.tr("Configuration copied"))
        case "installCommand":
            var report = MCPCommandLineSetup.install()
            if report.ok, !server.enabled {
                server.setEnabled(true)
                if server.enabled { report.message = L10n.tr("\(report.message) Allow local agents to control Cra is on now.") }
            }
            shared.agentCommandReport = report
        case "allProfiles": server.setAllProfiles(command.on == true)
        case "profile":
            // Unchecked under All profiles: every other one stays checked.
            let id = command.id
            guard id == nil || store.profile(id) != nil else { return false }
            if !server.profileAccess.isLimited {
                server.setAllProfiles(false)
                server.setProfile(id, allowed: false)
            } else { server.setProfile(id, allowed: !server.profileAccess.allows(id)) }
        case "forget": if let agent = server.agents.first(where: { $0.id == command.name }) { server.forget(agent) }
        case "copyPath": if let path = server.agents.first(where: { $0.id == command.name })?.launcherPath { order("copy", text: path) }
        case "revealAgent": if let path = server.agents.first(where: { $0.id == command.name })?.launcherPath { shared.reveal([URL(fileURLWithPath: path)]) }
        case "guide": open(page: DesktopAgents.guide, inProfile: nil)
        default: return false
        }
        return true
    }

    /// A row of DesktopAgents.sections.
    func set(agent id: String, to value: String) -> Bool {
        let server = MCPServer.shared
        guard let wanted = DesktopAgents.setting(id, to: value, in: server.shownSettings) else { return false }
        // By the server's own setters: some do more than keep it.
        server.allowsScripts = wanted.allowsScripts
        server.allowsHistory = wanted.allowsHistory
        server.approvesAgents = wanted.approvesAgents
        server.linger = wanted.linger
        server.pageGlow = wanted.pageGlow
        server.showsWork = wanted.showsWork
        server.showsWorkBehind = wanted.showsWorkBehind
        server.pillPerPage = wanted.pillPerPage
        server.agentCard = wanted.agentCard
        server.sidebarMark = wanted.sidebarMark
        return true
    }
}

extension MCPServer {
    /// The settings its page has rows for.
    var shownSettings: MCPSettings {
        var out = MCPSettings(allowsScripts: allowsScripts, allowsHistory: allowsHistory, approvesAgents: approvesAgents, linger: linger, pageGlow: pageGlow, pillPerPage: pillPerPage,
                              agentCard: agentCard, sidebarMark: sidebarMark)
        (out.showsWork, out.showsWorkBehind) = (showsWork, showsWorkBehind)
        return out
    }
}
#endif
