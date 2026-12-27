import CraCore
import CraEngine
import Foundation
import Observation

/// Settings ▸ Privacy ▸ Block lists ▸ Advanced… (PrivacyPane.swift's BlockListRows), while it is open.
struct BlockListsState: Encodable, Equatable {
    struct Row: Encodable, Equatable {
        /// "adaway" or "anudeep", else the list's address.
        var id: String
        var name: String
        var detail: String
        var on: Bool
        var count: String?
        var fetching = false
        var failure: String?
        var removable = false
    }
    struct Group: Encodable, Equatable {
        var title: String
        var selected: Int
        var open: Bool
        var rows: [Row]
    }
    var builtIn: [Row]
    var groups: [Group]
    var custom: [Row]
    var canUpdate: Bool
    /// Why the last address wasn't taken, and how many were.
    var problem: String?
    var taken: Int
    var failure: String?
    var personalOn: Bool
    var personal: String
    /// New each time Edit Ad Block Filters… asks for them to be typed in.
    var edits: Int?
    var personalCount: String?
}

/// A page's own part of the blocking, as BrowserManager keeps for each tab.
@MainActor
final class StyledPage {
    let browser: CraBrowser
    let style = PageStyle()
    init(id: UUID, url: String) { browser = CraBrowser(id: id, url: url) }
}

extension Shared {
    /// AppDelegate.startContentBlocking.
    func startBlocking() {
        CraEngineRuntime.orders = { verb, text, id, n in
            // At once from the main thread: a page's ads are hidden before they are seen. Each verb always comes from the same
            // thread, so its orders keep theirs.
            if Thread.isMainThread { return MainActor.assumeIsolated { Shared.running?.tellEngine(verb, id: id, text: text, n: n) } }
            DispatchQueue.main.async { MainActor.assumeIsolated { Shared.running?.tellEngine(verb, id: id, text: text, n: n) } }
        }
        FilterPageScripts.install(table: nil, inChromium: true)
        watch({ $0.store.settings.pausedFilterHosts ?? [] }) { BlockLists.shared.setPausedHosts($0) }
        watch({ $0.store.settings.hasActiveBlockFilters }) { CraEngineRuntime.setContentBlockingEnabled($0) }
        watch({ ($0.store.settings.adAwayEnabled ? ["adaway"] : []) + ($0.store.settings.anudeepEnabled ? ["anudeep"] : []) }) { BlockLists.shared.setBundledSources($0) }
        watch({ $0.store.settings.customBlocklists }) { BlockLists.shared.set(addresses: $0, clock: LiveScheduler.shared) }
        watch({ $0.store.settings.activePersonalFilters }) { BlockLists.shared.setPersonal($0) }
        watch({ $0.store.settings.fingerprintingProtection }) { [weak self] in self?.tellEngine("fingerprinting", n: $0 ? 1 : 0) }
        watch({ $0.store.settings.httpsOnly }) { [weak self] in self?.tellEngine("httpsOnly", n: $0 ? 1 : 0) }
        let refresh: () -> Void = { [weak self] in
            guard let self else { return }
            for (id, page) in pages { page.style.applyElementHiding(to: page.browser, settings: styleSettings(id)) }
        }
        BlockLists.shared.hidingChanged = refresh
        startBoosts()
    }

    /// AppDelegate.observeChanges: `then` at once, and after each change of what `read` gives.
    func watch<T: Equatable>(_ read: @escaping @MainActor (Shared) -> T, last: T? = nil, _ then: @escaping @MainActor (T) -> Void) {
        nonisolated(unsafe) var now = last
        now = withObservationTracking { read(self) } onChange: {
            Task { @MainActor [weak self] in self?.watch(read, last: now, then) }
        }
        if let now, now != last { then(now) }
    }

    /// A page's document is another one now.
    func committed(_ id: UUID, url: String) {
        if pages[id] == nil {
            loadedTurns += 1
            quietForLock(id)
        }
        let page = pages[id] ?? StyledPage(id: id, url: url)
        pages[id] = page
        page.browser.currentURL = url
        reader.left(id)
        sleep.loaded(id, url: url, now: sleepNow)
        if player.entry(id) != nil { player.navigated(id, audible: audible.contains(id)) }
        page.style.committed(page.browser, settings: styleSettings(id))
    }

    /// Its address changed; another site's only when the commit was told the wrong one (#869).
    func moved(_ id: UUID, to url: String) {
        guard let page = pages[id], page.browser.currentURL != url else { return }
        page.browser.currentURL = url
        sleep.loaded(id, url: url, now: sleepNow)
        page.style.addressChanged(to: url, in: page.browser, settings: styleSettings(id))
    }

    private func styleSettings(_ id: UUID) -> PageStyle.Settings {
        .init(blockCookieBanners: store.settings.blockCookieBanners, removesAdblockWarnings: store.settings.removesAdblockWarnings, keptLightCSS: { _ in "" },
              cookieBannerCSS: { [store] in store.cookieBannerCSS(item: id) },
              themeCSS: { [weak self] in self.flatMap { $0.store.themeDataCSS(item: id, systemDark: $0.store.settings.websiteAppearance.forcesDark ?? $0.systemDark) } })
    }
}

extension Shell {
    /// The Site Control Center's Ad Blocking row: nil on a page that isn't a site's.
    var blocksHere: Bool? { AppSettings.filterHost(shownURL).map { store.settings.pausedFilterHosts?.contains($0) != true } }

    func toggleBlocking() -> Bool {
        guard let host = AppSettings.filterHost(shownURL) else { return false }
        store.settings.toggleFilters(on: host)
        return true
    }

    var blockListsState: BlockListsState? {
        guard settingsPage == .privacy, showsBlockLists else { return nil }
        let lists = BlockLists.shared, settings = store.settings
        func row(_ address: String, _ name: String, _ detail: String, removable: Bool = false) -> BlockListsState.Row {
            let on = settings.customBlocklists.contains(address)
            return .init(id: address, name: name, detail: name == detail ? "" : detail, on: on, count: on ? lists.count(address)?.summary : nil,
                         fetching: lists.fetching.contains(address), failure: lists.failures[address], removable: removable)
        }
        return .init(
            builtIn: [.init(id: "adaway", name: "AdAway", detail: L10n.tr("Built in. Ad and tracker domains, in-app ads included."), on: settings.adAwayEnabled, count: lists.builtInCounts["adaway"]?.summary),
                      .init(id: "anudeep", name: "Anudeep’s Blacklist", detail: L10n.tr("Built in. Known advertising and tracking servers."), on: settings.anudeepEnabled, count: lists.builtInCounts["anudeep"]?.summary)],
            groups: DesktopFilterList.groups(selected: Set(settings.customBlocklists)).map { group in
                .init(title: group.category.title, selected: group.selectedCount, open: [.ads, .tracking, .security].contains(group.category),
                      rows: group.entries.map { row($0.address, $0.name, $0.detail) })
            },
            custom: settings.customFilterAddresses.map { row($0, lists.cached[$0]?.name ?? $0, $0, removable: true) },
            canUpdate: !settings.customBlocklists.isEmpty && lists.fetching.isEmpty, problem: blockListProblem, taken: blockListsTaken,
            failure: lists.networkFailure.map { DesktopWords.onThisComputer($0) },
            personalOn: settings.personalFiltersEnabled, personal: AdBlockFilters.draft(of: settings.personalBlockFilters), edits: filterEdit, personalCount: lists.personalCount(settings.personalBlockFilters).summary)
    }

    /// Edit Ad Block Filters…: My filters, its editor open (SettingsNavigation.editFilters).
    func editFilters() {
        open(settings: .privacy)
        settingsQuery = ""
        showsBlockLists = true
        filterEdits += 1
        filterEdit = filterEdits
    }

    /// `title` done to the list `url`.
    func run(blockLists command: ShellCommand) -> Bool {
        guard let action = command.title else { return false }
        if action != "add" { blockListProblem = nil }
        switch action {
        case "open": showsBlockLists = true
        case "close": (showsBlockLists, filterEdit) = (false, nil)
        case "update": store.settings.customBlocklists.forEach { BlockLists.shared.fetch($0) }
        case "turn":
            guard let list = command.url, let on = command.on else { return false }
            switch list {
            case "adaway": store.settings.adAwayEnabled = on
            case "anudeep": store.settings.anudeepEnabled = on
            case "personal": store.settings.personalFiltersEnabled = on
            default: store.settings.setFilterList(list, enabled: on)
            }
        case "file":
            (picksList, picksPlugin) = (true, false)
            order("pickFile")
        case "add", "picked":
            let lists = store.settings.customBlocklists
            switch action == "add" ? CustomBlocklist.adding(command.url ?? "", to: lists, httpsOnly: false) : CustomBlocklist.adding(URL(fileURLWithPath: command.path ?? "", isDirectory: false), to: lists) {
            case .invalid:
                blockListProblem = L10n.tr("Enter the list’s web address, like https://example.com/list.txt.")
                return true
            case .added(let next): if let address = next.last { store.settings.setFilterList(address, enabled: true) }
            case .alreadyAdded: break
            }
            blockListProblem = nil
            blockListsTaken += 1
        case "remove":
            guard let list = command.url, store.settings.customFilterAddresses.contains(list) else { return false }
            store.settings.forgetFilterList(list)
        case "personal":
            store.settings.personalBlockFilters = AdBlockFilters.saved(from: command.url ?? "")
        default: return false
        }
        return true
    }
}
