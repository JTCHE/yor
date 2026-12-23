import AppKit
import CraCore
import CraEngine
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Live folders (docs/live-folders.md): the Mac's own service (Services/LiveFolderManager.swift, LiveFolderPluginStore.swift),
/// its plugins run by PluginEngine.swift. Here, what the sidebar shows of them, their menus, and the way to the network.
extension ShellState {
    /// A live folder's row (SidebarRowViews.FolderRowModel).
    struct Live: Encodable {
        /// `pluginIcons`' key.
        var icon: String?
        var busy: Bool?
        var warning: Warning?
        /// The refresh button's tip.
        var help: String
        var status: DesktopLiveFolder.Status?
        var menuTitle: String
        var menu: [[DesktopLiveFolder.Item]]
        struct Warning: Encodable {
            /// An SF Symbol: "key" or "exclamationmark.triangle".
            var symbol: String
            var help: String
        }
    }
}

extension Shared {
    func startLiveFolders() {
        CraEngineRuntime.fetches = { url, json, headers, profile, done in
            MainActor.assumeIsolated { Shared.running?.fetch(url, json: json, headers: headers ?? [:], profile: profile, done) ?? done(0, url, "") }
        }
        LiveFolderManager.shared.start(store: store)
        liveFolderTurns()
        startNotifyMe()
    }

    /// The menus and tips say how long ago a folder was read: told again while someone may look.
    private func liveFolderTurns() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(30))
            guard let self, Shared.running === self else { return }
            if NSApplication.shared.isActive, !store.liveFolders.isEmpty { liveTurn += 1 }
            liveFolderTurns()
        }
    }

    /// The page of a tab moved.
    func liveFoldersSaw(_ tab: UUID, at url: String) {
        guard store.item(tab)?.isTab == true, !store.isIncognito(item: tab) else { return }
        LiveFolderManager.shared.pageChanged(tab: tab, to: url)
    }

    // MARK: The network

    /// A plugin's GET, or its POST of `json`, with the profile's own cookies once the engine can make it (`fetches`), and until then as nobody.
    func fetch(_ url: String, json: String? = nil, headers: [String: String], profile: String?, _ done: @escaping @Sendable (Int, String, String) -> Void) {
        // "\r\n" is one Character: the Mac's look for either lets it by.
        guard let address = URL(string: url), !headers.contains(where: { ($0.key + $0.value).utf8.contains { $0 < 32 } }) else { return done(0, url, "") }
        guard engineFetches else { return PlainFetch.get(address, json: json, headers: headers, done) }
        let id = UUID(), fields = (try? encoder.encode(headers)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        fetching[id] = { done($0, $1, $2) }
        tellEngine("fetch", id: id, text: url, title: fields, profile: profile.map { URL(fileURLWithPath: $0).lastPathComponent }, json: json)
        Task { @MainActor [weak self] in
            // The engine gives up after 20 s and says so; one that doesn't answer mustn't keep the plugin.
            try? await Task.sleep(for: .seconds(30))
            self?.fetching.removeValue(forKey: id)?(0, url, "")
        }
    }

    /// From the engine: it takes `fetch` orders, and what one of them got.
    func fetched(_ command: ShellCommand) -> Bool {
        if command.do == .fetches {
            engineFetches = command.on == true
            return true
        }
        guard let id = command.id, let done = fetching.removeValue(forKey: id), let status = command.n, let url = command.url else { return false }
        done(status, url, command.title ?? "")
        return true
    }
}

/// A GET, or a POST of JSON, with no cookies, its redirects told and not followed, within the engine's own limits (cra/fetch.mm).
private final class PlainFetch: NSObject, URLSessionTaskDelegate, Sendable {
    private static let session = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = 20
        return URLSession(configuration: configuration, delegate: PlainFetch(), delegateQueue: nil)
    }()

    static func get(_ url: URL, json: String?, headers: [String: String], _ done: @escaping @Sendable (Int, String, String) -> Void) {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        if let json {
            (request.httpMethod, request.httpBody) = ("POST", Data(json.utf8))
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        session.dataTask(with: request) { data, response, _ in
            guard let response = response as? HTTPURLResponse, let data, data.count <= 4 * 1024 * 1024 else { return done(0, url.absoluteString, "") }
            let next = (300..<400).contains(response.statusCode) ? response.value(forHTTPHeaderField: "Location").flatMap { URL(string: $0, relativeTo: url) } : nil
            done(response.statusCode, (next ?? response.url ?? url).absoluteString, String(decoding: data, as: UTF8.self))
        }.resume()
    }

    func urlSession(_: URLSession, task _: URLSessionTask, willPerformHTTPRedirection _: HTTPURLResponse, newRequest _: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

extension Shell {
    private var plugins: LiveFolderPluginStore { .shared }
    private var manager: LiveFolderManager { .shared }

    // MARK: What the sidebar shows

    /// The plugins' icons, SVG drawn in the ink of the row they are on, by plugin.
    var pluginIcons: [String: String]? {
        let icons = plugins.entries.mapValues { String(decoding: $0.icon.data, as: UTF8.self) }
        return incognito || icons.isEmpty ? nil : icons
    }

    func live(_ item: SidebarItem) -> ShellState.Live? {
        guard let live = item.liveFolder else { return nil }
        _ = shared.liveTurn
        let entry = plugins.entry(for: live), busy = manager.refreshing.contains(item.id)
        return .init(icon: entry?.package.manifest.id, busy: busy ? true : nil,
                     warning: LiveFolderText.warning(live).map { .init(symbol: $0.symbol, help: $0.help) }, help: LiveFolderText.refreshHelp(live),
                     status: store.isExpanded(item.id) ? DesktopLiveFolder.status(live, hasTabs: store.hasTabs(under: item.id)) : nil,
                     menuTitle: (entry?.presentation.menuTitle).map({ L10n.lookup($0) }) ?? item.title ?? L10n.tr("Live Folder"),
                     menu: DesktopLiveFolder.menu(live, presentation: entry?.presentation, refreshing: busy, updated: LiveFolderText.lastUpdate(live),
                                                  repositories: store.liveRepositories(item.id, fetched: manager.repositories[item.id]),
                                                  defaultInterval: LiveFolderManager.refreshInterval))
    }

    /// The plugin whose icon a live folder's tab shows: one with an icon of its own keeps it.
    func liveIcon(_ item: SidebarItem) -> String? {
        guard let tab = item.tab, tab.liveItemURL != nil, tab.customIconKey == nil else { return nil }
        return store.liveFolder(containing: item.id)?.liveFolder.flatMap(plugins.entry(for:))?.package.manifest.id
    }

    /// The space menu's Live Folders ▸; none in an incognito window (SpaceMenuLayout).
    func liveFolderKinds(in space: UUID) -> [DesktopLiveFolder.Item]? {
        guard !incognito, !plugins.entries.isEmpty else { return nil }
        let folders = store.liveFolders.filter { store.isInSpace($0.id, space) }
        return DesktopLiveFolder.kinds(plugins.entries.values.map { entry in
            let manifest = entry.package.manifest
            return .init(id: manifest.id, name: L10n.lookup(manifest.name), asks: entry.presentation.setup != nil,
                         folders: folders.filter { $0.liveFolder?.plugin?.id == manifest.id }.map { ($0.id, $0.liveFolder?.plugin?.instanceLabel) })
        }, standalone: store.isStandalone(space: space))
    }

    // MARK: What its menus and buttons do

    /// `title`: a DesktopLiveFolder.Action, "warning" for the row's warning button, or "status" for its line.
    func run(liveFolder command: ShellCommand) -> Bool {
        guard let id = command.id, let title = command.title else { return false }
        let action = DesktopLiveFolder.Action(rawValue: title)
        if action == .add {
            guard let entry = command.name.flatMap({ plugins.entries[$0] }), store.space(id) != nil else { return false }
            return add(entry, space: id)
        }
        guard let item = store.item(id), let live = item.liveFolder else { return false }
        // Where the menu and the line go is read here, never taken from the interface.
        let open = { [store] (url: String?) -> Bool in
            guard let url else { return false }
            store.createTab(url: url)
            return true
        }
        guard let action else {
            switch title {
            case "warning":
                guard let warning = LiveFolderText.warning(live) else { return false }
                if let url = warning.signInURL { return open(url) }
                manager.refresh(id)
                return true
            case "status": return open(DesktopLiveFolder.status(live, hasTabs: store.hasTabs(under: id))?.url)
            default: return false
            }
        }
        switch action {
        case .add: return false
        case .refresh:
            manager.refresh(id)
            return true
        case .open:
            let known = [live.plugin?.signIn].compactMap { $0 } + (live.plugin?.heldBackActions ?? [])
            return open(known.first { $0.url == command.url }?.url)
        case .interval:
            guard let seconds = command.url.flatMap(TimeInterval.init), plugins.entry(for: live)?.presentation.refreshIntervals?.contains(seconds) == true else { return false }
            store.updateLiveFolder(id) { $0.refreshInterval = seconds }
            manager.refreshStale()
            return true
        case .filter:
            guard let name = command.name, plugins.entry(for: live)?.presentation.filters.contains(where: { $0.id == name }) == true else { return false }
            store.updateLiveFolder(id) { live in
                if live.plugin?.filters.contains(name) == true { live.plugin?.filters.removeAll { $0 == name } } else { live.plugin?.filters.append(name) }
            }
        case .option:
            guard let name = command.name, let choice = command.url,
                  plugins.entry(for: live)?.presentation.optionGroups?.first(where: { $0.id == name })?.choices.contains(where: { $0.id == choice }) == true else { return false }
            store.updateLiveFolder(id) { $0.plugin?.settings[name] = choice }
        case .repository:
            guard let name = command.name else { return false }
            store.updateLiveFolder(id) { $0.filter.setRepository(name, hidden: !$0.filter.isRepositoryHidden(name)) }
        case .signInRequired: store.updateLiveFolder(id) { live in if let on = live.plugin?.signInRequired { live.plugin?.signInRequired = !on } }
        case .copyLinks:
            let links = store.tabs(under: id).compactMap { tab in tab.tab.map { (title: tab.displayTitle, url: $0.liveItemURL ?? $0.url) } }
            guard !links.isEmpty else { return false }
            order("copy", text: DesktopLiveFolder.markdown(links))
            return true
        case .delete: return ask(.deleteLiveFolder(item.title)) { [weak self] n, _ in if n == 0 { self?.store.deleteFolder(id) } }
        }
        manager.refresh(id, force: true)
        return true
    }

    /// A plugin's own command in the command bar ("New RSS Live Folder"): AppDelegate.perform.
    func addLiveFolder(command id: String) -> Bool {
        guard let entry = plugins.entry(forCommand: id) else { return false }
        if !store.isStandalone(window: window) { _ = add(entry, space: store.focusedSpaceID) }
        return true
    }

    /// SidebarMenus.addPluginFolder.
    private func add(_ entry: LiveFolderPluginStore.Entry, space: UUID) -> Bool {
        guard !store.isStandalone(space: space) else { return false }
        guard let setup = entry.presentation.setup else {
            create(entry, settings: [:], space: space)
            return true
        }
        return ask(.addLiveFolder(setup)) { [weak self] n, input in
            guard n == 0, let self else { return }
            let input = input.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let address = LiveFolderPluginConfiguration.normalizedAddress(input.isEmpty ? setup.defaultValue : input, allowQuery: setup.allowQuery == true) else {
                ask(.liveFolderAddress(refusedBy: setup)) { _, _ in }
                return
            }
            create(entry, settings: [setup.key: address], space: space)
        }
    }

    private func create(_ entry: LiveFolderPluginStore.Entry, settings: [String: String], space: UUID) {
        Task { @MainActor [weak self, store, manager] in
            do {
                var configuration = try LiveFolderManager.configuration(entry: entry, settings: settings, filters: entry.presentation.filters.filter(\.enabledByDefault).map(\.id))
                try await manager.updateSignIn(&configuration, entry: entry)
                guard let folder = store.createPluginFolder(configuration, title: L10n.lookup(entry.presentation.folderTitle), inSpace: space, legacySource: entry.package.manifest.legacySource) else { return }
                if let interval = entry.presentation.defaultRefreshInterval { store.updateLiveFolder(folder.id) { $0.refreshInterval = interval } }
                store.setExpanded(folder.id, true)
                manager.refresh(folder.id, force: true)
            } catch { self?.ask(.liveFolderFailed(error.localizedDescription)) { _, _ in } }
        }
    }
}

extension FileManager {
    /// To the system's own trash, for LiveFolderPluginStore.remove.
    @MainActor
    func trashItem(at url: URL, resultingItemURL: UnsafeMutablePointer<URL?>?) throws {
        #if os(Windows)
        Shared.running?.current?.order("recycleFile", text: url.path)
        #else
        let home = ProcessInfo.processInfo.environment["XDG_DATA_HOME"].flatMap { $0.hasPrefix("/") ? $0 : nil } ?? NSHomeDirectory() + "/.local/share"
        try XDGTrash.move(url.path, dataHome: home)
        #endif
    }
}
