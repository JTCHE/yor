import CraCore
import Foundation

/// Tidy on the line above Today (TidyTabsService.swift), by CraCore's rules: there is no Apple Intelligence here.
extension Shell {
    /// How the line shows it: "offered" beside Clear, "running" while the broom sweeps.
    func tidyState(of space: UUID) -> String? {
        guard !store.isBlank(space: space) else { return nil }
        if store.tidyingSpaces.contains(space) { return "running" }
        return store.settings.tidyTabs && store.canTidy(space) ? "offered" : nil
    }

    /// The rules answer at once: the groups come after one sweep of the broom, of the tabs that are there then.
    func tidy(_ space: UUID) -> Bool {
        guard tidyState(of: space) == "offered" else { return false }
        let store = store
        store.setTidying(space, true)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(TidyTabs.minimumRun))
            defer { store.setTidying(space, false) }
            guard store.settings.tidyTabs, store.space(space) != nil else { return }
            let tabs = store.tidyCandidates(space).prefix(TidyTabs.maximumTabs).map { item in
                TidyTabs.Tab(id: item.id, title: item.displayTitle, host: item.tab.flatMap { URL(string: $0.url)?.host } ?? "")
            }
            let groups = store.tabGroups(in: space).map { TidyTabs.ExistingGroup(id: $0.id, name: $0.title ?? "") }
            let plan = TidyTabs.plan(TidyTabs.ruleProposals(tabs, existingGroups: groups, kindName: Self.name), tabCount: tabs.count, existingGroups: groups)
            store.applyTidy(plan, tabIDs: tabs.map(\.id), in: space)
        }
        return true
    }

    private nonisolated static func name(of kind: TidyTabs.SiteKind) -> String {
        switch kind {
        case .mail: L10n.tr("Mail & Calendar")
        case .documents: L10n.tr("Documents")
        case .development: L10n.tr("Development")
        case .design: L10n.tr("Design")
        case .shopping: L10n.tr("Shopping")
        case .travel: L10n.tr("Travel")
        case .video: L10n.tr("Videos")
        case .music: L10n.tr("Music")
        case .social: L10n.tr("Social")
        case .news: L10n.tr("News")
        case .reference: L10n.tr("Reference")
        case .search: L10n.tr("Searches")
        case .assistants: L10n.tr("AI Assistants")
        case .money: L10n.tr("Money")
        case .games: L10n.tr("Games")
        case .work: L10n.tr("Work")
        }
    }
}
