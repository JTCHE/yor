#if !canImport(Darwin)
import CraCore
import Foundation
import Observation

/// The translator of every page (OnDeviceTranslator on the Mac): the languages on this computer, those on their way from Mozilla,
/// and the engine's hidden page that translates (cra_desktop/translator.cc), there while it has something to do. What is decided is
/// DesktopTranslation's.
@MainActor
@Observable
final class Translator {
    struct Download: Equatable {
        /// The models' ids.
        var models: [String]
        var received = 0
        var size: Int
    }
    enum Outcome { case here, cancelled, failed }

    @ObservationIgnored let catalog: DesktopTranslation.Catalog
    /// By id.
    private(set) var installed: [String: DesktopTranslation.Model] = [:]
    private(set) var download: Download?
    /// By the profile's folder.
    private(set) var choices: [String: DesktopTranslation.Choices]
    /// The incognito windows', never saved.
    private(set) var incognitoChoices = DesktopTranslation.Choices()
    @ObservationIgnored private let file = JSONStore<[String: DesktopTranslation.Choices]>("translation.json")

    @ObservationIgnored private let tell: (_ verb: String, _ text: String?) -> Void
    @ObservationIgnored private var transfer: UpdateTransfer?
    @ObservationIgnored private var turn = 0

    private struct Job { var progress: ([Int: String]) -> Void; var done: (Bool) -> Void }
    private enum Engine { case none, opening, ready }
    @ObservationIgnored private var engine = Engine.none
    @ObservationIgnored private var jobs: [Int: Job] = [:]
    /// What it is told once it is there.
    @ObservationIgnored private var waiting: [String] = []
    @ObservationIgnored private var count = 0
    @ObservationIgnored private var rest = 0

    static var folder: URL { AppPaths.supportDir.appendingPathComponent("Translation", isDirectory: true) }
    /// CRA_TRANSLATION_MODELS: a test's list, with its own host. CRA_TRANSLATION_IDLE: seconds.
    private static let environment = ProcessInfo.processInfo.environment
    private static let idle = environment["CRA_TRANSLATION_IDLE"].flatMap(Double.init) ?? DesktopTranslation.idle

    init(tell: @escaping (_ verb: String, _ text: String?) -> Void) {
        self.tell = tell
        let list = Self.environment["CRA_TRANSLATION_MODELS"] ?? Bundle.main.path(forResource: "models", ofType: "json", inDirectory: "ui/translator")
            ?? Bundle.main.path(forResource: "models", ofType: "json", inDirectory: "translation")
        catalog = list.flatMap { try? Data(contentsOf: URL(fileURLWithPath: $0)) }.flatMap { try? JSONDecoder().decode(DesktopTranslation.Catalog.self, from: $0) } ?? .none
        choices = file.load(or: { [:] })
        let folders = (try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? []
        for folder in folders {
            // A download that didn't end, of a run before.
            guard !folder.lastPathComponent.hasPrefix(".") else { try? FileManager.default.removeItem(at: folder); continue }
            guard let data = try? Data(contentsOf: folder.appendingPathComponent("model.json")), let model = try? JSONDecoder().decode(DesktopTranslation.Model.self, from: data),
                  model.isSafe, model.id == folder.lastPathComponent, model.files.values.allSatisfy({ FileManager.default.fileExists(atPath: folder.appendingPathComponent($0.name).path) }) else { continue }
            installed[model.id] = model
        }
    }

    // MARK: Choices

    func choices(_ profile: String?, incognito: Bool) -> DesktopTranslation.Choices { incognito ? incognitoChoices : choices[profile ?? "Default"] ?? .init() }
    func choose(_ profile: String?, incognito: Bool, _ change: (inout DesktopTranslation.Choices) -> Void) {
        guard !incognito else { return change(&incognitoChoices) }
        change(&choices[profile ?? "Default", default: .init()])
        file.save(choices)
    }
    /// Every profile's.
    func resetChoices() {
        incognitoChoices.reset()
        for profile in choices.keys { choices[profile]?.reset() }
        file.save(choices)
    }
    func flush() { file.flush() }

    // MARK: Languages

    /// Of the route from one language to another, the models that aren't here; nil when there is no route.
    func missing(from: String, to: String) -> [DesktopTranslation.Model]? { catalog.route(from: from, to: to)?.filter { installed[$0.id] == nil } }
    func isHere(_ route: [DesktopTranslation.Model]) -> Bool { route.allSatisfy { installed[$0.id] != nil } }

    /// The person agreed. One download at a time: `done` hears at once that another runs.
    func fetch(_ models: [DesktopTranslation.Model], done: @escaping (Outcome) -> Void) {
        guard download == nil, !models.isEmpty, models.allSatisfy(\.isSafe) else { return done(models.isEmpty ? .here : .failed) }
        turn += 1
        let mine = turn
        download = .init(models: models.map(\.id), size: models.reduce(0) { $0 + $1.size })
        Task { [weak self] in
            var before = 0
            for model in models {
                guard await self?.fetch(model, after: before, turn: mine) == true else { break }
                before += model.size
            }
            guard let self, turn == mine else { return }
            (download, transfer) = (nil, nil)
            done(models.allSatisfy { self.installed[$0.id] != nil } ? .here : .failed)
        }
        cancelled = done
    }
    @ObservationIgnored private var cancelled: ((Outcome) -> Void)?

    func cancelDownload() {
        guard download != nil else { return }
        turn += 1
        transfer?.cancel()
        (download, transfer) = (nil, nil)
        cancelled?(.cancelled)
    }

    /// Into a folder of its own, which takes its place once every file is the one it should be.
    private func fetch(_ model: DesktopTranslation.Model, after before: Int, turn mine: Int) async -> Bool {
        let files = FileManager.default, part = Self.folder.appendingPathComponent(".\(model.id)-\(mine)", isDirectory: true)
        defer { try? files.removeItem(at: part) }
        do { try files.createDirectory(at: part, withIntermediateDirectories: true) } catch { return false }
        var done = before
        for file in model.files.values.sorted(by: { $0.name < $1.name }) {
            guard turn == mine, let url = URL(string: catalog.host + file.at), url.scheme == "https" || Self.environment["CRA_TRANSLATION_MODELS"] != nil else { return false }
            let path = part.appendingPathComponent(file.name).path, start = done
            let transfer = UpdateTransfer(to: path) { [weak self] received, _ in
                Task { @MainActor [weak self] in
                    guard let self, turn == mine, received <= Int64(file.size) else { return }
                    let now = max(download?.received ?? 0, start + Int(received))
                    download?.received = now
                }
            }
            self.transfer = transfer
            guard await transfer.run(url), turn == mine else { return false }
            let sum = file.sha256
            guard await Task.detached(operation: { UpdateFiles.sha256(path) == sum }).value else {
                CraLog.note("translation: \(file.name) isn't the file it should be")
                return false
            }
            done += file.size
            guard turn == mine else { return false }
            download?.received = done
        }
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            try encoder.encode(model).write(to: part.appendingPathComponent("model.json"))
            let place = Self.folder.appendingPathComponent(model.id, isDirectory: true)
            try? files.removeItem(at: place)
            try files.moveItem(at: part, to: place)
        } catch {
            CraLog.note("translation: \(model.id) couldn't be kept: \(error.localizedDescription)")
            return false
        }
        installed[model.id] = model
        return true
    }

    /// Both ways.
    func remove(language: String) {
        let gone = installed.values.filter { [$0.from, $0.to].contains(language) && language != "en" }
        guard !gone.isEmpty else { return }
        // It may have one of them open.
        close()
        for model in gone {
            installed[model.id] = nil
            try? FileManager.default.removeItem(at: Self.folder.appendingPathComponent(model.id, isDirectory: true))
        }
    }

    // MARK: Translating

    private struct Asked: Encodable {
        struct Pair: Encodable { var from: String; var to: String; var folder: String; var files: [String: String] }
        var n: Int
        var route: [Pair]
        var texts: [String]
    }
    private struct Said: Decodable { var n: Int?; var from: Int?; var texts: [String]?; var done: Bool?; var error: String?; var ready: Bool? }

    /// `texts`, HTML of `<b i="N">` alone, through models that are here. `progress` gets them as they come, by their place.
    /// `done`: whether all did. The number, for `drop`.
    @discardableResult
    func translate(_ texts: [String], through route: [DesktopTranslation.Model], progress: @escaping ([Int: String]) -> Void, done: @escaping (Bool) -> Void) -> Int {
        count += 1
        rest += 1
        jobs[count] = .init(progress: progress, done: done)
        let pairs = route.map { installed[$0.id] ?? $0 }.map { Asked.Pair(from: $0.from, to: $0.to, folder: $0.id, files: $0.files.mapValues(\.name)) }
        say(Asked(n: count, route: pairs, texts: texts))
        return count
    }

    /// Nothing more is heard of it.
    func drop(_ n: Int) {
        guard jobs.removeValue(forKey: n) != nil else { return }
        struct Drop: Encodable { var `do` = "drop"; var n: Int }
        if engine != .none { say(Drop(n: n)) }
        rests()
    }

    private func say(_ what: some Encodable) {
        guard let data = try? JSONEncoder().encode(what) else { return }
        let text = String(decoding: data, as: UTF8.self)
        guard engine != .ready else { return tell("translatorSay", text) }
        waiting.append(text)
        guard engine == .none else { return }
        engine = .opening
        tell("translatorOpen", Self.folder.path)
        let mine = rest
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(30))
            if let self, engine == .opening, rest >= mine { gone() }
        }
    }

    /// From the engine: `title` "said" with the worker's `text`, or "gone": its page's process ended.
    func told(_ command: ShellCommand) -> Bool {
        guard command.title == "said" else {
            gone()
            return true
        }
        guard let said = try? JSONDecoder().decode(Said.self, from: Data((command.text ?? "").utf8)) else { return false }
        if said.ready == true {
            guard engine == .opening else { return false }
            engine = .ready
            for text in waiting { tell("translatorSay", text) }
            waiting = []
            return true
        }
        guard let n = said.n else {
            // Its worker didn't start.
            CraLog.note("translation: \(said.error ?? "")")
            close()
            return true
        }
        guard let job = jobs[n] else { return true }
        if let texts = said.texts, let from = said.from { job.progress(Dictionary(uniqueKeysWithValues: texts.enumerated().map { (from + $0.offset, $0.element) })) }
        guard said.error != nil || said.done == true else { return true }
        if let error = said.error { CraLog.note("translation: \(error)") }
        jobs[n] = nil
        rests()
        job.done(said.error == nil)
        return true
    }

    /// Nothing to do: its page closes after a while, and gives all its memory back.
    private func rests() {
        guard jobs.isEmpty else { return }
        rest += 1
        let mine = rest
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.idle))
            if let self, rest == mine, jobs.isEmpty { close() }
        }
    }

    private func close() {
        if engine != .none { tell("translatorClose", nil) }
        gone()
    }

    private func gone() {
        let left = jobs
        (engine, waiting, jobs) = (.none, [], [:])
        for (_, job) in left.sorted(by: { $0.key < $1.key }) { job.done(false) }
    }
}
#endif
