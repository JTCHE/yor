#if !canImport(Darwin)
import AppKit
import CraCore
import Foundation
import Observation

/// The import window (UI/Onboarding/ImportFlow.swift): browser, then its passwords or a file it exported, spaces, extensions, progress,
/// result. The Mac stages passwords and cookies and restarts; here the engine takes them into the open profile.
struct ImportState: Encodable {
    struct Browser: Encodable { var id: String; var name: String; var here: Bool }
    struct Row: Encodable { var id: Int; var title: String; var emoji: String; var tabs: Int; var on: Bool }
    /// Something the spaces step brings besides the spaces: "favorites", "archive" or "settings".
    struct Extra: Encodable { var id: String; var title: String; var detail: String; var on: Bool }
    struct Profile: Encodable { var id: String; var name: String; var on: Bool }
    /// One to add from the Chrome Web Store.
    struct Extension: Encodable { var id: String; var name: String; var version: String; var icon: String?; var on: Bool }
    /// `folder`: how many are in it. `at`: its place in the preview (ImportPreviewRow.id, between dots); `open`: of a folder that opens; `depth`: how many it is in.
    struct Item: Encodable { var title: String; var icon: String?; var folder: Int?; var split: Bool?; var at: String?; var open: Bool?; var depth: Int? }
    struct Preview: Encodable {
        var title: String
        var emoji: String
        var on: Bool
        var palette: DesktopPalette
        var favorites: [Item]
        var pinned: [Item]
        var today: [Item]
    }
    struct Tile: Encodable {
        struct Skip: Encodable { var title: String; var url: String; var reason: String }
        var id: String
        var title: String
        var detail: String
        var state: ImportFlow.TileState
        var skipped: [Skip]
        /// The skipped list for the clipboard.
        var text: String
    }
    var step: ImportFlow.Step
    var browsers: [Browser]
    var browser: String?
    var name: String
    var spaces: [Row]
    var extras: [Extra]
    var extensions: [Extension] = []
    var profiles: [Profile]
    var preview: Preview?
    /// The previewed space's first two colours and its accent, for the picture beside the steps; the interface has its own without them.
    var colours: [String]?
    var accent: String?
    var tiles: [Tile]
    /// The step's main button can be pressed.
    var ready: Bool
    var busy: Bool
    var finished: Bool
    var succeeded: Bool
    var problem: String?
    /// The first launch's own.
    var onboarding: OnboardingState?
    /// What the file step takes ("html", "csv", "md" for Arc's), and the one it has.
    var takes: String
    var file: String?
    /// What the browser keeps to itself, in a sentence.
    var kept: String?
}

@MainActor
@Observable
final class ImportFlow {
    enum Step: String, Encodable { case cover, defaultBrowser, privacy, source, unlock, file, spaces, extensions, progress, result, pins, personalize, outro }
    enum TileState: String, Encodable { case waiting, working, done, failed }
    struct Tile { var id: String; var title: String; var detail: String; var state = TileState.waiting; var report: ImportReport? }
    /// ImportFlow.swift's time on each tile, so each is seen to land.
    static let tileTime: Duration = .milliseconds(420)

    let sources = ImportSource.allCases
    let here: Set<String>
    var step = Step.source
    var source: ImportSource?
    var plan: ImportPlan?
    var problem: String?
    var selected: Set<Int> = []
    var favorites = true
    var archive = true
    var settings = true
    /// What it has from the Chrome Web Store.
    var extensions: [ImportableExtension] = []
    var pickedExtensions: Set<String> = []
    /// The space last pointed at or ticked.
    var preview: Int? { didSet { if preview != oldValue { openFolders = [] } } }
    /// The folders open in its picture.
    var openFolders: Set<[Int]> = []
    var profiles: [ChromiumProfile] = []
    var pickedProfiles: Set<String> = []
    var busy = false
    var credentials = ImportedCredentials()
    var credentialProblem: String?
    var credentialsAttempted = false
    var credentialsIn = false
    /// What the browser's own key opened, and what it doesn't: a file of passwords adds to the first.
    var unlocked: ImportedCredentials?
    var kept = KeptByBrowser()
    var file: String?
    var tiles: [Tile] = []
    var finished = false
    var firstSpace: UUID?
    @ObservationIgnored private let loader = ImportPlanLoader()
    @ObservationIgnored private var icons: [String: String] = [:]
    /// Goes up as the flow goes elsewhere: what was being read for before is dropped.
    @ObservationIgnored private var turn = 0
    private unowned let shared: Shared
    /// On the first launch: the steps before and after.
    let onboarding: Onboarding?

    init(_ shared: Shared, firstRun: Bool = false) {
        self.shared = shared
        here = Set(ImportSource.allCases.filter(\.isAvailable).map(\.id))
        onboarding = firstRun ? Onboarding(shared, here: here) : nil
        if firstRun { step = .cover }
    }

    // MARK: Source

    func pick(_ id: String) -> Bool {
        guard step == .source, here.contains(id), let next = sources.first(where: { $0.id == id }) else { return false }
        guard next != source else { return true }
        turn += 1
        (source, plan, problem, file) = (next, nil, nil, nil)
        (credentials, credentialProblem, credentialsAttempted, credentialsIn, icons) = (.init(), nil, false, false, [:])
        (unlocked, kept, extensions, pickedExtensions) = (nil, .init(), [], [])
        Task {
            let found = await Task.detached(priority: .userInitiated) { next.extensions() }.value
            if source == next { (extensions, pickedExtensions) = (found, Set(found.map(\.id))) }
        }
        if next.needsExportedFile { loader.cancel() } else {
            loader.load({ try next.plan() }) { [weak self] result in
                switch result {
                case .success(let plan): self?.take(plan)
                case .failure(let error): self?.problem = Self.words(error)
                }
            }
        }
        profiles = next.credentialProfiles
        pickedProfiles = Set(profiles.map(\.id))
        return true
    }

    private func take(_ new: ImportPlan) {
        plan = new
        selected = Set(new.spaces.indices)
        preview = new.spaces.isEmpty ? nil : 0
        (favorites, archive, settings) = (!new.favorites.isEmpty, !new.archive.isEmpty, !new.settings.isEmpty)
    }

    private var takesFile: Bool { source?.kind.takesExportedFile == true }

    /// The step's main button.
    var ready: Bool {
        switch step {
        case .source: source != nil && (plan != nil || takesFile)
        case .unlock: !busy
        case .file: file != nil && !busy
        case .spaces: !selected.isEmpty || (favorites && plan?.favorites.isEmpty == false) || (archive && plan?.archive.isEmpty == false) || (settings && plan?.settings.isEmpty == false)
            || !extensions.isEmpty
        case .progress: finished
        default: true
        }
    }

    /// Whether the window closes.
    func next() -> Bool {
        guard ready else { return false }
        switch step {
        case .source:
            switch source?.kind {
            case .bookmarksFile, .safari, .firefox, .zen: step = .file
            default: profiles.isEmpty ? toSpaces() : (step = .unlock)
            }
        case .unlock: unlock()
        case .file: toSpaces()
        case .spaces: extensions.isEmpty ? run() : (step = .extensions)
        case .extensions: run()
        case .progress:
            guard credentialsAttempted else { return ended() }
            step = .result
        case .result:
            if succeeded { return ended() }
            (credentialProblem, credentialsIn) = (nil, false)
            step = source?.keychainService == nil ? .file : .unlock
        case .cover: step = onboarding?.isDefault == true ? .privacy : .defaultBrowser
        case .defaultBrowser:
            onboarding?.applySystem()
            step = .privacy
        case .privacy: step = .source
        case .pins:
            onboarding?.pin()
            step = .personalize
        case .personalize: step = .outro
        case .outro: return true
        }
        return false
    }

    /// The import part is over: the window shuts, or the first launch goes on.
    private func ended() -> Bool {
        guard let onboarding else { return true }
        step = onboarding.offersPins ? .pins : .personalize
        if step == .pins { onboarding.loadPins(from: finished ? source : nil) }
        return false
    }

    func skip() -> Bool {
        switch step {
        case .unlock:
            turn += 1
            (busy, problem, credentials, credentialsAttempted, unlocked, kept) = (false, nil, .init(), false, nil, .init())
            toSpaces()
        case .file:
            forgetFile()
            if takesFile { return ended() }
            toSpaces()
        case .extensions:
            pickedExtensions = []
            run()
        case .result: return ended()
        case .defaultBrowser: step = .privacy
        case .source where onboarding != nil: return ended()
        default: break
        }
        return false
    }

    func back() {
        guard [.unlock, .file, .spaces, .extensions].contains(step) else { return }
        turn += 1
        (busy, problem) = (false, nil)
        step = step == .extensions && hasSpaces ? .spaces : .source
    }

    /// The space picker, or straight on when the browser had nothing for the sidebar.
    private func toSpaces() {
        if hasSpaces { step = .spaces } else if extensions.isEmpty { run() } else { step = .extensions }
    }

    private var hasSpaces: Bool { plan.map { !$0.spaces.isEmpty || !$0.favorites.isEmpty || !$0.archive.isEmpty } ?? false }

    // MARK: Passwords and cookies

    private func unlock() {
        guard let source, let service = source.keychainService, let account = source.keychainAccount else { return }
        let picked = profiles.filter { pickedProfiles.contains($0.id) }
        guard !picked.isEmpty else { return toSpaces() }
        turn += 1
        let now = turn
        (busy, problem, unlocked, kept) = (true, nil, nil, .init())
        Task {
            let bound = await Task.detached(priority: .userInitiated) { Result { try BoundSecrets.count(in: picked) } }.value
            guard now == turn else { return }
            guard case .success(let bound) = bound else {
                (busy, problem) = (false, DesktopWords.closeFirst(source.name))
                return
            }
            let result = await Task.detached(priority: .userInitiated) { () -> Result<ImportedCredentials, Error> in
                guard let secret = ChromiumCrypto.keychainSecret(service: service, account: account) else {
                    return .failure(CredentialImportError.keychainDenied(source.name))
                }
                return Result { try ChromiumImporter.credentials(browser: source.name, profiles: picked, secret: secret, cookies: true, passwords: true) }
            }.value
            guard now == turn else { return }
            (busy, credentialsAttempted) = (false, true)
            switch result {
            case .success(let read):
                (credentials, unlocked, kept) = (read, read, bound)
                // Its own export has the passwords.
                if bound.passwords > 0 { return step = .file }
            case .failure(let error): (credentials, credentialProblem) = (.init(), Self.words(error))
            }
            toSpaces()
        }
    }

    /// A file the interface read: its name and what is in it.
    func read(file name: String, text: String) -> Bool {
        guard step == .file, let source, !busy else { return false }
        turn += 1
        let now = turn, bookmarks = takesFile
        (busy, problem) = (true, nil)
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<SafariExport, Error> in
                Result {
                    guard bookmarks else {
                        let logins = name.lowercased().hasSuffix(".csv") ? PasswordCSV.logins(in: text) : []
                        if logins.isEmpty { throw SafariExportError.invalid }
                        return SafariExport(plan: ImportPlan(source: source.name), logins: logins, topSites: [])
                    }
                    if source.id == ImportSourceList.arcFile {
                        guard ArcDataFile.takes(fileName: name) else { throw ArcDataFile.Problem.notArcs }
                        return SafariExport(plan: try ArcDataFile.plan(text, source: source.name), logins: [], topSites: [])
                    }
                    // The Mac's reader takes the file itself.
                    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cra-bookmarks-\(UUID().uuidString)", isDirectory: true)
                    defer { try? FileManager.default.removeItem(at: folder) }
                    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                    let copy = folder.appendingPathComponent("bookmarks").appendingPathExtension((name as NSString).pathExtension)
                    try Data(text.utf8).write(to: copy)
                    return try BookmarksFileImporter.read(copy)
                }
            }.value
            guard now == turn else { return }
            busy = false
            switch result {
            case .success(let export):
                file = name
                if bookmarks { take(export.plan) }
                func key(_ login: ImportedLogin) -> [String] { [login.signonRealm, login.username] }
                let there = Set(export.logins.map(key))
                credentials = ImportedCredentials(cookies: unlocked?.cookies ?? [], logins: export.logins + (unlocked?.logins ?? []).filter { !there.contains(key($0)) })
                credentialsAttempted = unlocked != nil || !export.logins.isEmpty
            case .failure(let error): (file, problem) = (nil, error.localizedDescription)
            }
        }
        return true
    }

    func forgetFile() {
        turn += 1
        (busy, file, problem, credentials, credentialsAttempted) = (false, nil, nil, unlocked ?? .init(), unlocked != nil)
        if takesFile { plan = nil }
    }

    // MARK: Importing

    private func run() {
        let plan = plan ?? ImportPlan(source: source?.name ?? "")
        let selection = plan.selecting(spaces: selected, favorites: favorites)
        // A tile with only skips still shows, so a file that could not be read is seen.
        let expected = selection.report(includeArchive: archive)
        var all: [Tile] = []
        if !selection.spaces.isEmpty { all.append(.init(id: "spaces", title: L10n.tr("Spaces"), detail: L10n.plural("%lld spaces", one: "%lld space", selection.spaces.count))) }
        if expected[.tabs].isShown { all.append(.init(id: "tabs", title: L10n.tr("Tabs & Folders"), detail: L10n.plural("%lld tabs", one: "%lld tab", expected[.tabs].copied))) }
        if expected[.favorites].isShown { all.append(.init(id: "favorites", title: L10n.tr("Favorites"), detail: L10n.plural("%lld favorites", one: "%lld favorite", expected[.favorites].copied))) }
        if expected[.archive].isShown { all.append(.init(id: "archive", title: L10n.tr("Archive"), detail: L10n.plural("%lld tabs", one: "%lld tab", expected[.archive].copied))) }
        if !credentials.logins.isEmpty { all.append(.init(id: "passwords", title: L10n.tr("Passwords"), detail: L10n.plural("%lld passwords", one: "%lld password", credentials.logins.count))) }
        if !credentials.cookies.isEmpty { all.append(.init(id: "cookies", title: L10n.tr("Sign-ins"), detail: L10n.plural("%lld cookies", one: "%lld cookie", credentials.cookies.count))) }
        if settings && !plan.settings.isEmpty { all.append(.init(id: "settings", title: L10n.tr("Settings"), detail: L10n.tr("Auto-archive"))) }
        (tiles, finished, step) = (all, false, .progress)

        var bringing = selection
        let adding = extensions.filter { pickedExtensions.contains($0.id) }
        if !adding.isEmpty {
            all.insert(.init(id: "extensions", title: L10n.tr("Extensions"), detail: L10n.plural("%lld pages", one: "%lld page", adding.count)), at: all.firstIndex { $0.id == "settings" } ?? all.count)
            tiles = all
            // Each one's page in the Chrome Web Store, where it is added: a folder below the first space's pinned tabs.
            let pages = adding.map { ImportedItem(customTitle: $0.name, pageTitle: $0.name, url: $0.page) }
            if bringing.spaces.isEmpty { bringing.spaces.append(ImportedSpace(title: plan.source, emoji: "🌐", theme: nil)) }
            bringing.spaces[0].pinned.append(ImportedItem(customTitle: L10n.tr("Extensions to Add"), pageTitle: L10n.tr("Extensions to Add"), url: nil, isFolder: true, children: pages))
        }
        var result = shared.store.apply(bringing, includeArchive: archive, includeSettings: settings)
        BoostStore.shared.adopt(selection.boosts)
        // The tabs' tile counts the browser's own.
        result.report = expected
        firstSpace = result.spaceIDs.first
        if let source, source.kind.keepsTypedHistory {
            shared.store.importTypedHistory(userData: source.dataDir, sources: result.historySources, kind: source.kind)
        }
        shared.takeIcons(of: selection, archive: archive)
        let taken = credentials
        turn += 1
        let now = turn
        Task {
            for i in all.indices {
                tiles[i].state = .working
                if ["passwords", "cookies"].contains(tiles[i].id) {
                    // Both go in one order; the first tile gives it.
                    if !credentialsIn && credentialProblem == nil {
                        credentialsIn = await shared.takeCredentials(taken)
                        if !credentialsIn { credentialProblem = L10n.tr("Cra could not save the imported passwords and cookies.") }
                    }
                } else if tiles[i].id == "spaces" { tiles[i].detail = L10n.plural("%lld spaces", one: "%lld space", result.spaces) }
                else if let kind = ["tabs": ImportKind.tabs, "favorites": .favorites, "archive": .archive][tiles[i].id] {
                    tiles[i].detail = result.report[kind].summary
                    tiles[i].report = result.report[kind]
                }
                try? await Task.sleep(for: Self.tileTime)
                guard now == turn else { return }
                tiles[i].state = ["passwords", "cookies"].contains(tiles[i].id) && !credentialsIn ? .failed : .done
            }
            // Nothing readable in the profiles picked is still an answer.
            if credentialsAttempted && taken.isEmpty && credentialProblem == nil { credentialsIn = true }
            credentials = .init()
            finished = true
        }
    }

    private static func words(_ error: Error) -> String {
        #if os(Windows)
        DesktopWords.onThisComputer(error.localizedDescription, .windows)
        #else
        DesktopWords.onThisComputer(error.localizedDescription)
        #endif
    }

    /// The passwords of its file are no longer missing.
    private var keptSentence: String? {
        KeptByBrowser(passwords: file == nil ? kept.passwords : 0, cookies: kept.cookies).sentence(browser: source?.name ?? "")
    }

    var succeeded: Bool { credentialProblem == nil && credentialsIn }

    // MARK: State

    /// An icon as the other browser had it, for the interface.
    static func shown(_ icon: Data) -> String? { SiteIcon.mediaType(of: icon).map { "data:\($0);base64," + icon.base64EncodedString() } }

    private func icon(_ path: String?) -> String? {
        guard let path else { return nil }
        if let known = icons[path] { return known }
        let made = (try? Data(contentsOf: URL(fileURLWithPath: path))).flatMap(Self.shown)
        icons[path] = made
        return made
    }

    /// ImportFlowArt.swift's, for a space without a theme.
    static func plain(dark: Bool) -> SpaceTheme {
        SpaceTheme(colors: dark ? ["#2A3440", "#151A20"] : ["#DCE6F0", "#C4D3E2"], intensity: 1, noise: 0.2, appearance: dark ? "dark" : "light")
    }

    /// What opens in the preview: a folder with something in it.
    private static func inside(_ item: ImportedItem) -> [ImportedItem]? { item.isFolder && item.split == nil && !item.children.isEmpty ? item.children : nil }

    func state(systemDark: Bool) -> ImportState {
        func item(_ it: ImportedItem) -> ImportState.Item {
            // A split's panes share its row.
            let title = it.split != nil && it.customTitle == nil ? it.children.map { item($0).title }.joined(separator: " + ") : it.customTitle ?? (it.pageTitle.isEmpty ? it.url.map { URL(string: $0)?.host ?? $0 } ?? "" : it.pageTitle)
            return .init(title: title, icon: icon(it.faviconPath), folder: it.isFolder && it.split == nil ? it.children.count : nil, split: it.split == nil ? nil : true)
        }
        func rows(_ items: [ImportedItem], _ list: Int) -> [ImportState.Item] {
            ImportPreviewRows.rows(items, list: list, open: openFolders, children: Self.inside).map { row in
                var one = item(row.item)
                (one.at, one.depth) = (row.id.map(String.init).joined(separator: "."), row.depth == 0 ? nil : row.depth)
                if Self.inside(row.item) != nil { one.open = row.isOpen }
                return one
            }
        }
        let byID = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, $0) })
        var state = ImportState(step: step, browsers: [], browser: source?.id, name: source?.name ?? "", spaces: [], extras: [], profiles: [], preview: nil, tiles: [],
                                ready: ready, busy: busy, finished: finished, succeeded: succeeded, problem: problem, takes: !takesFile ? "csv" : source?.id == ImportSourceList.arcFile ? "md" : "html", file: file)
        let spaces = plan?.spaces ?? []
        if let theme = preview.flatMap({ spaces.indices.contains($0) ? spaces[$0].theme : nil }), let first = theme.colors.first {
            (state.colours, state.accent) = ([first, theme.colors.count > 1 ? theme.colors[1] : first], theme.accent ?? first)
        }
        switch step {
        case .source:
            state.browsers = ImportSourceList.ordered(sources.map(\.id), importable: here).compactMap { byID[$0] }.map { .init(id: $0.id, name: $0.name, here: here.contains($0.id)) }
            // The picked card counts them.
            state.spaces = spaces.enumerated().map { .init(id: $0, title: $1.title, emoji: "", tabs: $1.itemCount, on: selected.contains($0)) }
        case .file, .result: state.kept = keptSentence
        case .unlock: state.profiles = profiles.map { .init(id: $0.id, name: $0.name, on: pickedProfiles.contains($0.id)) }
        case .spaces:
            state.spaces = spaces.enumerated().map { .init(id: $0, title: $1.title, emoji: $1.emoji, tabs: $1.itemCount, on: selected.contains($0)) }
            if let plan {
                if !plan.favorites.isEmpty { state.extras.append(.init(id: "favorites", title: L10n.tr("Favorites"), detail: L10n.tr("\(plan.favorites.count) in your current space"), on: favorites)) }
                if !plan.archive.isEmpty { state.extras.append(.init(id: "archive", title: L10n.tr("Archived Tabs"), detail: L10n.plural("%lld tabs", one: "%lld tab", plan.archive.count), on: archive)) }
                if !plan.settings.isEmpty {
                    state.extras.append(.init(id: "settings", title: L10n.tr("Settings"), detail: plan.settings.linkRoutes.isEmpty ? L10n.tr("Auto-archive, sidebar width and toolbar")
                                                                                       : L10n.tr("Auto-archive, toolbar and Air Traffic Control"), on: settings))
                }
            }
            if let preview, spaces.indices.contains(preview) {
                let space = spaces[preview]
                let tops = (space.favorites + (favorites ? plan?.favorites ?? [] : [])).filter { !$0.isFolder }
                state.preview = .init(title: space.title, emoji: space.emoji, on: selected.contains(preview), palette: DesktopPalette(theme: space.theme ?? Self.plain(dark: systemDark), systemDark: systemDark),
                                      favorites: tops.map(item), pinned: rows(space.pinned, 0), today: rows(space.today, 1))
            }
        case .extensions:
            // The picture's ground.
            let theme = preview.flatMap { spaces.indices.contains($0) ? spaces[$0].theme : nil } ?? Self.plain(dark: systemDark)
            state.preview = .init(title: "", emoji: "", on: true, palette: DesktopPalette(theme: theme, systemDark: systemDark), favorites: [], pinned: [], today: [])
            state.extensions = extensions.map { .init(id: $0.id, name: $0.name, version: $0.version, icon: $0.icon.flatMap(Self.shown), on: pickedExtensions.contains($0.id)) }
        case .progress:
            state.tiles = tiles.map { t in
                .init(id: t.id, title: t.title, detail: t.detail, state: t.state, skipped: (t.report?.skipped ?? []).map { .init(title: $0.title, url: $0.url, reason: $0.reason.text) },
                      text: t.report?.plainText ?? "")
            }
        default: break
        }
        state.onboarding = onboarding?.state(systemDark: systemDark)
        return state
    }
}

extension Shell {
    func run(importing command: ShellCommand) -> Bool {
        guard let flow = importFlow, let action = command.title else { return false }
        if let done = flow.onboarding.flatMap({ run(onboarding: $0, command) }) { return done }
        switch action {
        case "close":
            guard flow.onboarding == nil else { return false }
            closeImport()
        case "pick": return flow.pick(command.url ?? "")
        case "next":
            guard flow.ready else { return false }
            if flow.next() { closeImport() }
        case "skip": if flow.skip() { closeImport() }
        case "back": flow.back()
        case "space":
            guard let n = command.n, flow.plan?.spaces.indices.contains(n) == true else { return false }
            if command.on == true { flow.selected.insert(n) } else { flow.selected.remove(n) }
            flow.preview = n
        case "preview":
            guard let n = command.n, flow.plan?.spaces.indices.contains(n) == true else { return false }
            flow.preview = n
        case "favorites": flow.favorites = command.on == true
        case "archive": flow.archive = command.on == true
        case "extension":
            guard let id = command.url, flow.extensions.contains(where: { $0.id == id }) else { return false }
            if command.on == true { flow.pickedExtensions.insert(id) } else { flow.pickedExtensions.remove(id) }
        case "folder":
            guard flow.step == .spaces, let at = command.url?.split(separator: ".").map({ Int($0) }), at.count > 1, !at.contains(nil) else { return false }
            flow.openFolders.formSymmetricDifference([at.compactMap { $0 }])
        case "settings": flow.settings = command.on == true
        case "profile":
            guard let id = command.url, flow.profiles.contains(where: { $0.id == id }) else { return false }
            if command.on == true { flow.pickedProfiles.insert(id) } else { flow.pickedProfiles.remove(id) }
        case "file": return flow.read(file: command.name ?? "", text: command.url ?? "")
        case "forgetFile": flow.forgetFile()
        default: return false
        }
        return true
    }

    /// Shut, on the first space it brought; never in the middle of the import.
    private func closeImport() {
        guard let flow = importFlow, flow.step != .progress || flow.finished else { return }
        importFlow = nil
        // Only here, so quitting half-way shows it again (AppDelegate.importFinished).
        if flow.onboarding != nil { store.settings.hasSeenImportPrompt = true }
        if let first = flow.firstSpace, store.space(first) != nil { store.focusSpace(first) }
    }
}

/// What the engine has been given of an import, and is to answer about.
@MainActor
final class ImportHandoff {
    static let shared = ImportHandoff()
    var history: ((Int) -> Void)?
    var credentials: [UUID: CheckedContinuation<Bool, Never>] = [:]
}

extension Shared {
    /// AppDelegate's: a whole history goes into Chromium's, now or, cut short, at the next launch.
    func startImports() {
        SidebarStore.wholeHistory.engine = { [weak self] file, query, _, done in
            guard let self else { return done(-2) }
            ImportHandoff.shared.history = done
            tellEngine("importHistory", text: json(["path": file.path, "query": query]))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [weak self] in self?.store.takeWholeHistory(atLaunch: true) }
    }

    func historyTaken(_ added: Int) {
        let done = ImportHandoff.shared.history
        ImportHandoff.shared.history = nil
        done?(added)
    }

    private func json(_ value: some Encodable) -> String { (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "" }

    func takeCredentials(_ credentials: ImportedCredentials) async -> Bool {
        guard !credentials.isEmpty else { return true }
        let id = UUID()
        return await withCheckedContinuation { answer in
            ImportHandoff.shared.credentials[id] = answer
            // Chromium offers a password only for the kind of sign-in it was saved for (#2492).
            var given = credentials
            for i in given.logins.indices { given.logins[i].scheme = SavedLoginScheme.forImport(source: given.logins[i].scheme, realm: given.logins[i].signonRealm) }
            tellEngine("importCredentials", id: id, text: json(given))
        }
    }

    func credentialsTaken(_ id: UUID, _ saved: Bool) -> Bool {
        guard let answer = ImportHandoff.shared.credentials.removeValue(forKey: id) else { return false }
        answer.resume(returning: saved)
        return true
    }

    /// The icons the plan came with, for Chromium's favicon store: the sidebar's tabs have theirs before they are opened.
    func takeIcons(of plan: ImportPlan, archive: Bool) {
        var icons: [String: String] = [:]
        func walk(_ items: [ImportedItem]) {
            for item in items {
                walk(item.children)
                if let url = item.url, let path = item.faviconPath { icons[url] = path }
            }
        }
        walk(plan.favorites)
        for space in plan.spaces { [space.favorites, space.pinned, space.today].forEach(walk) }
        if archive { for entry in plan.archive { if let path = entry.faviconPath { icons[entry.url] = path } } }
        if !icons.isEmpty { tellEngine("importIcons", text: json(icons)) }
    }
}
#endif
