import CraCore
import Foundation

/// Settings' search engines (SearchEnginePicker, CustomSearchEngineRows).
struct EnginesState: Encodable {
    struct Custom: Encodable { var id: UUID; var name, keyword, address: String }
    struct Blocked: Encodable { var name, engine: String }
    /// A site Tab searches by itself (SiteShortcutRows); `changed`: its address is another than Cra's.
    struct Site: Encodable { var name, host, address: String; var changed: Bool? }
    var list: [Custom]
    var sites: [Site]
    /// The site `problem` is about.
    var problemHost: String?
    var problem: String?
    var hint: String
    var taken: Int
    var blocked: Blocked?
}

extension Shell {
    private var searching: SearchEngines { .shared }
    /// The one chosen in Settings ▸ Profiles; General's is Default's.
    private var enginesProfile: UUID? { settingsPage == .profiles ? settingsProfile : nil }
    private var path: String? { store.profilePath(profile: enginesProfile) }
    private var currentEngine: ChromiumSearchEngine { searching.defaultEngine(profilePath: path, legacy: store.settings.searchEngine) }

    private var choices: [ChromiumSearchEngine] {
        // A profile that never loaded has no list of its own yet: Default's built-in engines are the same ones.
        let own = searching.keywords(profilePath: path).filter(\.isBuiltIn), builtIn = own.isEmpty ? searching.keywords(profilePath: nil).filter(\.isBuiltIn) : own
        return .init(ChromiumSearchEngine.settingsChoices(builtIn: builtIn, custom: store.settings.customSearchEngines, current: currentEngine))
    }

    var engineChoice: (choices: [DesktopSettings.Option], value: String) {
        (choices.map { .init(value: $0.keyword, title: $0.name) }, currentEngine.keyword)
    }

    /// SpaceEngineRows.rows.
    var spacesElsewhere: [SpaceSearchElsewhere] {
        SpaceSearchElsewhere.list(store.spaces(usingProfile: enginesProfile), default: currentEngine, among: searching.keywords(profilePath: path, custom: store.settings.customSearchEngines))
    }

    var enginesState: EnginesState {
        .init(list: store.settings.customSearchEngines.map { .init(id: $0.id, name: $0.name, keyword: $0.keyword, address: $0.address) },
              sites: SiteSearch.all.map { site in
                  let changed = store.settings.siteSearchAddresses[site.host]
                  return .init(name: site.name, host: site.host, address: changed ?? site.url, changed: changed == nil ? nil : true)
              }, problemHost: engineProblem == nil ? nil : engineProblemHost, problem: engineProblem,
              hint: CustomSearchEngine.Problem.noQuery.message, taken: enginesTaken,
              blocked: engineWaiting.flatMap { waiting in searching.of(path).controller.map { .init(name: $0.name, engine: waiting.name) } })
    }

    /// SearchEnginePicker's key beside Kagi: what it says, and whether a link is set.
    var kagiKey: DesktopSettings.Key? {
        guard KagiSessionLink.offers(currentEngine) else { return nil }
        let token = KagiSessionLink.token(of: currentEngine)
        return .init(value: "kagiLink", title: token.map { L10n.tr("Kagi private session link \(KagiSessionLink.masked($0))") } ?? L10n.tr("Add a Kagi private session link…"), on: token != nil)
    }

    func askForKagiLink() -> Bool {
        guard KagiSessionLink.offers(currentEngine) else { return false }
        let path = path
        return ask(.kagiLink(KagiSessionLink.token(of: currentEngine))) { [weak self] n, pasted in
            if n == 2 { return SearchEngines.shared.setKagi(nil, profilePath: path) }
            guard n == 0, let self else { return }
            guard let token = KagiSessionLink.token(in: pasted) else { _ = self.ask(.notKagiLink) { _, _ in }; return }
            SearchEngines.shared.setKagi(token, profilePath: path)
        }
    }

    func pickEngine(_ keyword: String) -> Bool {
        guard let engine = choices.first(where: { $0.keyword == keyword }) else { return false }
        if let controller = searching.of(path).controller, ExtensionSearchControl.mustTurnOff(controller: controller.id, current: currentEngine.keyword, picked: keyword) {
            engineWaiting = engine
            return true
        }
        setEngine(engine, profile: enginesProfile)
        return true
    }

    private func setEngine(_ engine: ChromiumSearchEngine, profile: UUID?) {
        engineWaiting = nil
        let folder = SearchEngines.folder(store.profilePath(profile: profile))
        // Shown at once; the engine's list says the same as it takes it.
        searching.known[folder, default: .init()].current = engine
        if ProfileSearchEngine.appSettingFollows(profile: profile), let legacy = SearchEngine.allCases.first(where: { ChromiumSearchEngine($0).keyword == engine.keyword }) { store.settings.searchEngine = legacy }
        guard let json = try? JSONEncoder().encode(SearchEngines.Report(engine)) else { return }
        shared.order("setSearchEngine", text: String(decoding: json, as: UTF8.self), title: folder, in: window)
    }

    func run(engines command: ShellCommand) -> Bool {
        if command.do == .searchEngines {
            guard let told = command.engines else { return false }
            let folder = command.profile ?? "Default", engines = told.map(\.engine), first = searching.known[folder]?.asked != true
            searching.told(folder) { known in
                known.engines = engines
                known.current = engines.first { $0.keyword == command.title }
                known.spaceTriggers = command.on == true
                known.controller = command.url.map { ($0, command.name ?? $0) }
                (known.asked, known.loaded) = (true, true)
            }
            searching.seedSiteSearches(profilePath: folder == "Default" ? nil : folder)
            // Cra's older setting goes to Chrome once, while nobody picked an engine there; a new profile takes Default's.
            let profile = store.profiles.first { $0.directoryName == folder }?.id
            if first, command.back == false, store.settings.searchEngine != .google, folder == "Default" || profile != nil {
                setEngine(.migrating(store.settings.searchEngine, among: engines), profile: profile)
            }
            return true
        }
        (engineProblem, engineProblemHost) = (nil, nil)
        switch command.title {
        case "add":
            guard let address = command.url, CustomSearchEngine.canAdd(address) else { return false }
            switch store.settings.addSearchEngine(address, others: searching.keywords(profilePath: path)) {
            case .success: enginesTaken += 1
            case .failure(let reason): engineProblem = reason.message
            }
        case "edit":
            guard let id = command.id, let name = command.name, let keyword = command.keyword,
                  let before = store.settings.customSearchEngines.first(where: { $0.id == id }) else { return false }
            let isCurrent = before.isSame(as: currentEngine)
            // Chrome's copy of it, when it is the default, isn't another engine.
            if let reason = store.settings.editSearchEngine(id, name: name, keyword: keyword, others: searching.keywords(profilePath: path).filter { !before.isSame(as: $0) }) {
                engineProblem = reason.message
                break
            }
            enginesTaken += 1
            if isCurrent, let engine = store.settings.customSearchEngines.first(where: { $0.id == id }) { setEngine(engine.chromium, profile: enginesProfile) }
        case "site":
            guard let address = command.url, let host = command.keyword, SiteSearch.all.contains(where: { $0.host == host }) else { return false }
            if let reason = store.settings.setSiteSearchAddress(address, forHost: host) { (engineProblem, engineProblemHost) = (reason.message, host) } else { enginesTaken += 1 }
        case "siteReset":
            guard let host = command.keyword else { return false }
            store.settings.siteSearchAddresses[host] = nil
        case "remove":
            guard let id = command.id else { return false }
            store.settings.removeSearchEngine(id)
        case "turnOff":
            guard let waiting = engineWaiting, let controller = searching.of(path).controller else { return false }
            let folder = SearchEngines.folder(path)
            shared.order("turnOffExtension", text: controller.id, title: folder, in: window)
            searching.known[folder]?.controller = nil
            setEngine(waiting, profile: enginesProfile)
        case "cancel": engineWaiting = nil
        case "clear": break
        default: return false
        }
        return true
    }
}
