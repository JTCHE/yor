import CraCore
import Foundation

/// Settings ▸ Websites that open links ▸ Websites… (LinkHandlersView.swift).
struct LinkHandlersState: Encodable {
    struct Row: Encodable { var n: Int; var host: String; var detail: String; var scheme: String; var tip: String }
    struct Group: Encodable { var id: String; var name: String?; var rows: [Row] }
    var groups: [Group]
}

extension Shell {
    var linkHandlersState: LinkHandlersState? {
        guard settingsPage == .behavior, showsLinkHandlers else { return nil }
        let groups = linkHandlerFolders.compactMap { folder, name -> LinkHandlersState.Group? in
            guard let sites = shared.linkHandlers[folder], !sites.isEmpty else { return nil }
            return .init(id: folder, name: name, rows: sites.enumerated().map { .init(n: $0, host: $1.host, detail: $1.detail, scheme: $1.scheme, tip: $1.blocked ? L10n.tr("Let it ask again") : L10n.tr("Stop it opening these links")) })
        }
        return .init(groups: groups.count > 1 ? groups : groups.map { .init(id: $0.id, rows: $0.rows) })
    }

    private var linkHandlerFolders: [(String, String)] { [("Default", store.profileName(nil))] + store.profiles.map { ($0.directoryName, $0.name) } }

    /// `title`: close, or remove, the row `n` of the profile's folder `url`; without one, the engine's list.
    func run(linkHandlers command: ShellCommand) -> Bool {
        switch command.title {
        case nil:
            guard let told = command.text else { return false }
            shared.linkHandlers = LinkHandlerSites.told(told)
        case "close": showsLinkHandlers = false
        case "remove":
            guard let folder = command.url, let n = command.n, let sites = shared.linkHandlers[folder], sites.indices.contains(n) else { return false }
            shared.tellEngine("removeLinkHandler", text: folder, title: "\(sites[n].scheme) \(sites[n].url)", n: sites[n].blocked ? 1 : 0)
        default: return false
        }
        return true
    }
}
