import CraCore
import Foundation

/// Settings ▸ Behavior ▸ Air Traffic Control… (AirTrafficControlView.swift) and Command bar ▸ Quick Actions (QuickActionsView.swift).
struct RoutesState: Encodable {
    /// `more`: its other addresses, any of which will do.
    struct Route: Encodable { var id: UUID; var match: String; var text: String; var more: [String]?; var to: Target }
    /// Where links open: "recent", "little" or a space's id; `little`: the space of the Little Window, "recent" or its id.
    struct Target: Encodable { var opens: String; var little: String? }
    var routes: [Route]
    var usual: Target
}

struct QuickActionsState: Encodable {
    /// `script` or `url`.
    struct Row: Encodable { var alias: String; var url: String?; var script: String? }
    var rows: [Row]
    var template = QuickActionInvocation.template
    /// Why the last one wasn't taken; `taken` goes up with each that was.
    var problem: String?
    var taken: Int
}

extension Shell {
    var routesState: RoutesState? {
        guard settingsPage == .behavior, showsRoutes else { return nil }
        return .init(routes: store.settings.linkRoutes.map { .init(id: $0.id, match: $0.match.rawValue, text: $0.text, more: $0.additionalTexts.isEmpty ? nil : $0.additionalTexts, to: target($0.destination)) }, usual: target(store.settings.defaultLinkDestination))
    }

    /// A route to a deleted space opens in the most recent one, and says so.
    private func target(_ destination: LinkDestination) -> RoutesState.Target {
        let known = { (id: UUID?) in id.flatMap { id in self.store.orderedSpaces.contains { $0.id == id } ? id.uuidString : nil } ?? "recent" }
        return switch destination {
        case .mostRecentSpace: .init(opens: "recent")
        case .space(let id): .init(opens: known(id))
        case .littleWindow(let id): .init(opens: "little", little: known(id))
        }
    }

    /// `value`: a target's `opens`; choosing Little Window again keeps its space.
    private func destination(_ value: String, from old: LinkDestination) -> LinkDestination? {
        if value == "recent" { return .mostRecentSpace }
        if value == "little" { return old.isLittleWindow ? old : .littleWindowInUse }
        return space(value).map(LinkDestination.space)
    }

    private func space(_ value: String) -> UUID? { UUID(uuidString: value).flatMap { id in store.orderedSpaces.contains { $0.id == id } ? id : nil } }

    /// `title`: close, add, or for the route `id` (none: Default) remove, match, text, opens or little, to `url`, or move to the place `n`;
    /// addAddress, and with its address `n` text or removeAddress: the last one takes the route with it.
    func run(routes command: ShellCommand) -> Bool {
        let value = command.url ?? "", at = command.id.flatMap { id in store.settings.linkRoutes.firstIndex { $0.id == id } }
        guard command.id == nil || at != nil else { return false }
        var to = at.map { store.settings.linkRoutes[$0].destination } ?? store.settings.defaultLinkDestination
        switch command.title {
        case "close": showsRoutes = false
        case "add": store.settings.linkRoutes.append(LinkRoute())
        case "remove":
            guard let at else { return false }
            store.settings.linkRoutes.remove(at: at)
        case "move":
            guard let id = command.id, at != nil, let n = command.n else { return false }
            store.settings.linkRoutes = LinkRouteList.moved(store.settings.linkRoutes, id: id, to: n)
        case "match":
            guard let at, let match = LinkMatchStyle(rawValue: value) else { return false }
            store.settings.linkRoutes[at].match = match
        case "text":
            guard let at else { return false }
            var texts = store.settings.linkRoutes[at].texts
            guard texts.indices.contains(command.n ?? 0) else { return false }
            texts[command.n ?? 0] = value
            store.settings.linkRoutes[at].texts = texts
        case "addAddress":
            guard let at else { return false }
            store.settings.linkRoutes[at].additionalTexts.append("")
        case "removeAddress":
            guard let at, let n = command.n else { return false }
            var texts = store.settings.linkRoutes[at].texts
            guard texts.indices.contains(n) else { return false }
            texts.remove(at: n)
            if texts.isEmpty { store.settings.linkRoutes.remove(at: at) } else { store.settings.linkRoutes[at].texts = texts }
        case "opens", "little":
            if command.title == "opens" {
                guard let new = destination(value, from: to) else { return false }
                to = new
            } else {
                guard to.isLittleWindow, value == "recent" || space(value) != nil else { return false }
                to = .littleWindow(space: space(value))
            }
            if let at { store.settings.linkRoutes[at].destination = to } else { store.settings.defaultLinkDestination = to }
        default: return false
        }
        return true
    }

    // MARK: Quick Actions

    var quickActionsState: QuickActionsState? {
        guard settingsPage == .commandBar, showsQuickActions else { return nil }
        let rows = store.quickActions.entries.sorted { $0.key < $1.key }.map { alias, action in
            switch action {
            case .url(let url): QuickActionsState.Row(alias: alias, url: url)
            case .javaScript(let script): QuickActionsState.Row(alias: alias, script: script)
            }
        }
        return .init(rows: rows, problem: quickActionProblem, taken: quickActionsTaken)
    }

    /// `title`: close, remove the alias `name`, or save it, in place of `path`'s, for the address `url` or the script `text`.
    func run(quickActions command: ShellCommand) -> Bool {
        quickActionProblem = nil
        switch command.title {
        case "close": showsQuickActions = false
        case "remove":
            guard let name = command.name, store.quickActions.entries[name] != nil else { return false }
            store.removeQuickAction(name)
        case "save":
            guard let name = command.name, let action = command.text.map(QuickAction.javaScript) ?? command.url.map(QuickAction.url) else { return false }
            quickActionProblem = store.saveQuickAction(alias: name, action: action, replacing: command.path)
            if quickActionProblem == nil { quickActionsTaken += 1 }
        default: return false
        }
        return true
    }
}
