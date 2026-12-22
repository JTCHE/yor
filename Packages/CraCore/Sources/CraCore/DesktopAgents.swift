import Foundation

/// Settings ▸ AI ▸ Agents on Windows and Linux: its rows and words (AgentsPane.swift, MCPAgentTiles.swift, CommandLineRow.swift).
public enum DesktopAgents {
    public static let guide = "https://github.com/yorbrowser/yor/blob/main/docs/desktop-agents.md"

    private static func toggle(_ id: String, _ title: String, _ detail: String, _ on: Bool) -> DesktopSettings.Row {
        .init(id: id, title: title, detail: detail, value: on ? "on" : "off")
    }

    /// What agents may do. Until agents are let in there is one line that says so.
    public static func sections(_ s: MCPSettings, on: Bool) -> [DesktopSettings.Section] {
        let title = L10n.tr("What agents may do")
        guard on else { return [.init(title: title, rows: [], footnote: L10n.tr("What agents may do shows here once you allow local agents to control Cra."))] }
        var rows = [
            toggle("agentScripts", L10n.tr("Let agents run JavaScript in pages"), L10n.tr("Scripts can read pages, passwords, network bodies, headers and mocks."), s.allowsScripts),
            toggle("agentHistory", L10n.tr("Let agents read your history"), L10n.tr("Agents can search your history, not only open tabs."), s.allowsHistory),
            toggle("agentApproval", L10n.tr("Approve local agents without asking"), L10n.tr("Any program on this computer can use Cra right away, without asking you first."), s.approvesAgents),
            DesktopSettings.Row(id: "agentLinger", title: L10n.tr("Keep an agent on screen for"), detail: L10n.tr("How long the agent’s cursor and face stay after its last step."),
                                value: String(s.linger.rawValue), options: MCPAgentPresence.Linger.allCases.map { .init(value: String($0.rawValue), title: spoken($0)) }),
            toggle("agentGlow", L10n.tr("Glow on the page an agent controls"), L10n.tr("The page an agent works in glows softly at its edges while the agent works."), s.pageGlow),
            toggle("agentShowsWork", L10n.tr("Show what agents do"), L10n.tr("Pages an agent opens show as tabs, so you can watch it work."), s.showsWork),
        ]
        if s.showsWork {
            rows.append(.init(id: "agentShowsWorkBehind", title: L10n.tr("Open them"), detail: "", value: s.showsWorkBehind ? "on" : "off",
                              options: [.init(value: "off", title: L10n.tr("In front")), .init(value: "on", title: L10n.tr("In the background"))]))
        }
        rows += [
            toggle("agentPillPerPage", L10n.tr("Show the pill only on pages the agent works in"), L10n.tr("Each page an agent works in gets its own pill."), s.pillPerPage),
            toggle("agentCard", L10n.tr("Agent card in the sidebar"), L10n.tr("A sidebar card shows what the agent is doing. Click it to go there."), s.agentCard),
            .init(id: "agentMark", title: L10n.tr("Mark in the sidebar"), detail: L10n.tr("How the sidebar marks the tabs an agent works in, besides its face."), value: s.sidebarMark.rawValue,
                  options: MCPAgentPresence.SidebarMark.allCases.map { .init(value: $0.rawValue, title: $0.title) }),
        ]
        return [.init(title: title, rows: rows)]
    }

    static func spoken(_ linger: MCPAgentPresence.Linger) -> String {
        linger == .minute ? L10n.tr("1 minute") : L10n.tr("\(String(linger.rawValue)) seconds")
    }

    /// `settings` with `value` in the row `id`; nil for a row or a value there isn't.
    public static func setting(_ id: String, to value: String, in settings: MCPSettings) -> MCPSettings? {
        var out = settings
        switch id {
        case "agentLinger":
            guard let linger = Int(value).flatMap(MCPAgentPresence.Linger.init(rawValue:)) else { return nil }
            out.linger = linger
            return out
        case "agentMark":
            guard let mark = MCPAgentPresence.SidebarMark(rawValue: value) else { return nil }
            out.sidebarMark = mark
            return out
        default: break
        }
        guard value == "on" || value == "off" else { return nil }
        let on = value == "on"
        switch id {
        case "agentScripts": out.allowsScripts = on
        case "agentHistory": out.allowsHistory = on
        case "agentApproval": out.approvesAgents = on
        case "agentGlow": out.pageGlow = on
        case "agentShowsWork": out.showsWork = on
        case "agentShowsWorkBehind": out.showsWorkBehind = on
        case "agentPillPerPage": out.pillPerPage = on
        case "agentCard": out.agentCard = on
        default: return nil
        }
        return out
    }
    public static func has(_ id: String) -> Bool { ["agentLinger", "agentMark"].contains(id) || setting(id, to: "on", in: .init()) != nil }

    // MARK: Its cards' words

    /// AgentProfilesModel.summary.
    public static func profiles(_ access: MCPProfileAccess, ids: [UUID?], name: (UUID?) -> String) -> String {
        guard access.isLimited else { return L10n.tr("All profiles") }
        let on = ids.filter { access.allows($0) }.map(name)
        return on.isEmpty ? L10n.tr("No profiles") : on.joined(separator: ", ")
    }
    public static func profilesNote(_ access: MCPProfileAccess, ids: [UUID?]) -> String? {
        guard access.isLimited else { return nil }
        return access.allowsAny(of: ids) ? L10n.tr("Agents can’t see the other profiles.") : L10n.tr("Agents can’t use any profile until you choose one.")
    }

    public static func word(_ state: MCPEntryState) -> String {
        switch state {
        case .current: "current"
        case .outdated: "outdated"
        case .unreadable: "unreadable"
        case .absent: "absent"
        }
    }
    public static func tile(_ name: String, _ state: MCPEntryState, installed: Bool) -> (word: String, tip: String) {
        let tip = switch state {
        case _ where !installed: L10n.tr("Cra didn’t find \(name) on this computer.")
        case .current: L10n.tr("Cra is in \(name)’s MCP settings.")
        case .outdated: L10n.tr("\(name) has Cra at another location. Click to point it at this Cra.")
        case .unreadable: L10n.tr("\(name)’s settings file isn’t one Cra can change safely. Copy the configuration and add it by hand.")
        case .absent: L10n.tr("Add Cra to \(name)’s MCP settings.")
        }
        let word = switch state {
        case .current: L10n.tr("Added")
        case .outdated: L10n.tr("Update")
        case .unreadable: L10n.tr("Can’t edit")
        case .absent: installed ? L10n.tr("Add") : L10n.tr("Not on this computer")
        }
        return (word, tip)
    }
    public static func commandWord(_ state: MCPEntryState) -> String {
        switch state {
        case .current: L10n.tr("Installed")
        case .outdated: L10n.tr("Update")
        case .absent, .unreadable: L10n.tr("Install")
        }
    }
}
