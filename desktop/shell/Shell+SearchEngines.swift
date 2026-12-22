import CraCore
import Foundation

/// Settings' search engines (SearchEnginePicker, CustomSearchEngineRows).
struct EnginesState: Encodable {
    struct Custom: Encodable { var id: UUID; var name, keyword, address: String }
    struct Blocked: Encodable { var name, engine: String }
    var list: [Custom]
    var problem: String?
    var hint: String
    var taken: Int
    var blocked: Blocked?
}

extension Shell {
    private var searching: SearchEngines { .shared }
    private var currentEngine: ChromiumSearchEngine { searching.defaultEngine(profilePath: nil, legacy: store.settings.searchEngine) }

    private var choices: [ChromiumSearchEngine] {
        .init(ChromiumSearchEngine.settingsChoices(builtIn: searching.engines.filter(\.isBuiltIn), custom: store.settings.customSearchEngines, current: currentEngine))
    }

    var engineChoice: (choices: [DesktopSettings.Option], value: String) {
        (choices.map { .init(value: $0.keyword, title: $0.name) }, currentEngine.keyword)
    }

    var enginesState: EnginesState {
        .init(list: store.settings.customSearchEngines.map { .init(id: $0.id, name: $0.name, keyword: $0.keyword, address: $0.address) }, problem: engineProblem,
              hint: CustomSearchEngine.Problem.noQuery.message, taken: enginesTaken,
              blocked: engineWaiting.flatMap { waiting in searching.controller.map { .init(name: $0.name, engine: waiting.name) } })
    }

    func pickEngine(_ keyword: String) -> Bool {
        guard let engine = choices.first(where: { $0.keyword == keyword }) else { return false }
        if let controller = searching.controller, ExtensionSearchControl.mustTurnOff(controller: controller.id, current: currentEngine.keyword, picked: keyword) {
            engineWaiting = engine
            return true
        }
        setEngine(engine)
        return true
    }

    private func setEngine(_ engine: ChromiumSearchEngine) {
        engineWaiting = nil
        // Shown at once; the engine's list says the same as it takes it.
        searching.current = engine
        if let legacy = SearchEngine.allCases.first(where: { ChromiumSearchEngine($0).keyword == engine.keyword }) { store.settings.searchEngine = legacy }
        guard let json = try? JSONEncoder().encode(SearchEngines.Report(engine)) else { return }
        order("setSearchEngine", text: String(decoding: json, as: UTF8.self))
    }

    func run(engines command: ShellCommand) -> Bool {
        if command.do == .searchEngines {
            guard let told = command.engines else { return false }
            searching.engines = told.map(\.engine)
            searching.current = searching.engines.first { $0.keyword == command.title }
            searching.spaceTriggers = command.on == true
            searching.controller = command.url.map { ($0, command.name ?? $0) }
            // Cra's older setting goes to Chrome once, while nobody picked an engine there.
            if !searching.asked, command.back == false, store.settings.searchEngine != .google {
                setEngine(.migrating(store.settings.searchEngine, among: searching.engines))
            }
            searching.asked = true
            return true
        }
        engineProblem = nil
        switch command.title {
        case "add":
            guard let address = command.url, CustomSearchEngine.canAdd(address) else { return false }
            switch store.settings.addSearchEngine(address, others: searching.engines) {
            case .success: enginesTaken += 1
            case .failure(let reason): engineProblem = reason.message
            }
        case "edit":
            guard let id = command.id, let name = command.name, let keyword = command.keyword,
                  let before = store.settings.customSearchEngines.first(where: { $0.id == id }) else { return false }
            let isCurrent = before.isSame(as: currentEngine)
            // Chrome's copy of it, when it is the default, isn't another engine.
            if let reason = store.settings.editSearchEngine(id, name: name, keyword: keyword, others: searching.engines.filter { !before.isSame(as: $0) }) {
                engineProblem = reason.message
                break
            }
            enginesTaken += 1
            if isCurrent, let engine = store.settings.customSearchEngines.first(where: { $0.id == id }) { setEngine(engine.chromium) }
        case "remove":
            guard let id = command.id else { return false }
            store.settings.removeSearchEngine(id)
        case "turnOff":
            guard let waiting = engineWaiting, let controller = searching.controller else { return false }
            order("turnOffExtension", text: controller.id)
            searching.controller = nil
            setEngine(waiting)
        case "cancel": engineWaiting = nil
        case "clear": break
        default: return false
        }
        return true
    }
}
