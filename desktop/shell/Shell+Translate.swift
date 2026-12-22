import CraCore
import Foundation

// Page translation (BrowserManager+Translation, TranslatePopover, SelectionTranslator, TranslatedSitePrompts): Chromium says a
// page's language, page.js (desktop/ui/public/translator) takes its texts and puts them back, and Translator turns them into the
// other language on this computer.

/// The page's button and line, the popover, and a selection's.
struct TranslateState: Encodable {
    struct Popover: Encodable {
        var page: UUID
        /// It hangs from the sidebar's address, not from the bar's button.
        var field: Bool?
        var prompt: String
        var detail: String?
        var button: String
        var options: [[MenuRow]]
        /// Before a download: the button is Cancel's neighbour, and there are no options.
        var asks: Bool?
        /// 0 to 1, while the languages come; `detail` says how much.
        var progress: Double?
    }
    struct Selection: Encodable {
        var page: UUID
        /// Of the page, from its top left, and the side the popover is on.
        var x: Double
        var y: Double
        var side: SelectionTranslation.PopoverSide
        var text: String?
        var note: String?
        var asks: String?
        var progress: Double?
    }
    /// The page shown, when it has the button.
    var page: UUID?
    var translated: Bool?
    var line: String?
    var narrow: String?
    var popover: Popover?
    var selection: Selection?
}
extension SelectionTranslation.PopoverSide: @retroactive Encodable {}

/// The popover that is open.
struct TranslateAsk: Equatable {
    var page: UUID
    var field = false
    /// The languages it asks to download first, and what for.
    var missing: [DesktopTranslation.Model] = []
    var to: String?
    /// "Always Translate" began it: kept once the languages are here.
    var always: String?
}
/// The selection being translated.
struct TranslateSelection: Equatable {
    var n: Int
    var page: UUID
    var text: String
    var anchor: SelectionTranslation.PopoverAnchor
    var answer: SelectionTranslation.Answer?
    var missing: [DesktopTranslation.Model] = []
    var from = "", to = ""
    var job: Int?
}

/// A page that is translated, as it goes on.
struct TranslationRun {
    var gen: Int
    var route: [DesktopTranslation.Model]
    var to: String
    var began: Double
    /// When it last gave a text.
    var last: Double
    var jobs: Set<Int> = []
    var gave = false
    /// Its frames were asked, and haven't answered yet.
    var asking = false
}

// MARK: Pages

extension Shared {
    private var clock: Double { ProcessInfo.processInfo.systemUptime }
    /// The window that has the page, and the tab it stands for: a Peek's is the one it came from.
    private func holder(of page: UUID) -> (shell: Shell?, tab: UUID) {
        if store.item(page) != nil { return (windows.values.first { $0.panesShown.contains(page) }, page) }
        let shell = windows.values.first { $0.peeks[page] != nil || $0.littlePage?.id == page }
        return (shell, shell?.peeks[page]?.source ?? page)
    }
    func profile(translating page: UUID) -> (folder: String?, incognito: Bool) {
        let tab = holder(of: page).tab
        return (store.profilePath(item: tab).map { URL(fileURLWithPath: $0).lastPathComponent }, store.isIncognito(item: tab))
    }
    func translateChoices(_ page: UUID) -> DesktopTranslation.Choices {
        let of = profile(translating: page)
        return translator.choices(of.folder, incognito: of.incognito)
    }
    private func choose(_ page: UUID, _ change: (inout DesktopTranslation.Choices) -> Void) {
        let of = profile(translating: page)
        translator.choose(of.folder, incognito: of.incognito, change)
    }
    func translateOffer(_ page: UUID) -> DesktopTranslation.Offer {
        guard let of = translations[page] else { return .none }
        return DesktopTranslation.offer(of, reads: DesktopTexts.preferred, choices: translateChoices(page), catalog: translator.catalog, installed: translator.isHere)
    }

    /// From the engine, once it has read the page `id`: `title` its language, `on` when it asks not to be translated.
    func pageLanguage(_ command: ShellCommand) -> Bool {
        guard let id = command.id, let url = command.url else { return false }
        // Chromium reads a document again as it finishes loading: that changes nothing of what is under way.
        let before = translations[id]
        if let before, !before.isOriginal { return true }
        // One come back from the last pages keeps what was done in it.
        if before == nil, translatedOnce.contains(id) { tellEngine("evaluateFrames", id: id, text: "globalThis.__craTranslate?.stop()") }
        endTranslation(id)
        translations[id] = .init(url: url, language: command.title ?? "", refuses: command.on == true)
        tellTranslateMenus([id])
        // Not one the person has just put back.
        if before?.source != translations[id]?.source, case .atOnce(let to) = translateOffer(id) { translate(id, to: to) }
        return true
    }

    /// Another document, or none.
    func translationGone(_ id: UUID) {
        endTranslation(id)
        if translations[id] != nil { translations[id] = nil }
        for shell in windows.values { shell.translationLeft(id) }
    }
    /// The same document at another address.
    func translationMoved(_ id: UUID, to url: String) {
        guard let page = translations[id], page.url != url else { return }
        translations[id]?.url = url
        for shell in windows.values { shell.translationLeft(id) }
        tellTranslateMenus([id])
    }

    /// The page's menu has "Translate to <language>", which the engine shows by itself.
    func tellTranslateMenus(_ pages: [UUID]? = nil) {
        for id in pages ?? Array(translations.keys) {
            guard let page = translations[id] else { continue }
            tellEngine("translateMenu", id: id, text: page.isOriginal ? translateOffer(id).target.map(DesktopTranslation.menuTitle) ?? "" : "")
        }
    }

    /// The models are here: the page's texts, those near the screen first, and the others as they come near.
    func translate(_ id: UUID, to language: String) {
        guard let page = translations[id], let route = translator.catalog.route(from: page.source, to: language), translator.isHere(route), agent != nil else { return }
        endTranslation(id)
        translationTurns += 1
        translatedOnce.insert(id)
        translationRuns[id] = .init(gen: translationTurns, route: route, to: language, began: clock, last: clock)
        translations[id]?.phase = .translating(to: language)
        tellTranslateMenus([id])
        look(id, translationTurns)
    }

    private var agent: String? { Self.translateAgent }
    private static let translateAgent: String? = Bundle.main.path(forResource: "page", ofType: "js", inDirectory: "ui/translator").flatMap { try? String(contentsOfFile: $0, encoding: .utf8) }

    /// Asks every frame for its next texts, then again after a while.
    private func look(_ id: UUID, _ gen: Int) {
        guard let run = translationRuns[id], run.gen == gen, !run.asking else { return }
        // Not in sight, or enough on its way.
        if holder(of: id).shell != nil, run.jobs.count < 2 {
            translationRuns[id]?.asking = true
            tellEngine("evaluateFrames", id: id, text: "(globalThis.__craTranslate?.take(\(gen)))||'new'", title: awaits { [weak self] said in self?.took(id, gen, said) })
        }
        let pause = DesktopTranslation.pause(quiet: clock - run.last)
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(pause))
            guard let self, translationRuns[id]?.gen == gen else { return }
            // No answer: its page is loading, or gone.
            translationRuns[id]?.asking = false
            look(id, gen)
        }
    }

    /// `said`: by frame, what page.js gave there, or "new" where it isn't.
    private func took(_ id: UUID, _ gen: Int, _ said: String) {
        guard let run = translationRuns[id], run.gen == gen else { return }
        let frames = (try? JSONDecoder().decode([String: String].self, from: Data(said.utf8))) ?? [:]
        var waits = false
        for (frame, said) in frames.sorted(by: { (Int($0.key) ?? 0) < (Int($1.key) ?? 0) }) {
            guard let frame = Int(frame) else { continue }
            if said == "new", let agent {
                waits = true
                tellEngine("evaluateFrame", id: id, text: "\(agent);globalThis.__craTranslate.start(\(gen),'\(run.to)',\(DesktopTranslation.readsRightToLeft(run.to)))", n: frame)
                continue
            }
            guard let taken = try? JSONDecoder().decode(DesktopTranslation.Taken.self, from: Data(said.utf8)) else { continue }
            waits = waits || taken.more || taken.out > 0
            if !taken.u.isEmpty { send(taken.u, of: id, frame: frame, run) }
        }
        guard let now = translationRuns[id], !now.gave, now.jobs.isEmpty, !waits, clock - now.began > 3 else { return }
        // As the Mac: a page with no text to translate says it failed.
        failTranslation(id)
    }

    private func send(_ texts: [DesktopTranslation.Taken.Text], of id: UUID, frame: Int, _ run: TranslationRun) {
        var left = Set(texts.indices), job = 0
        translationRuns[id]?.gave = true
        translationRuns[id]?.last = clock
        job = translator.translate(texts.map(\.html), through: run.route, progress: { [weak self] done in
            guard let self, translationRuns[id]?.gen == run.gen else { return }
            left.subtract(done.keys)
            put(done.compactMap { texts.indices.contains($0.key) ? (texts[$0.key].id, $0.value) : nil }, of: id, frame: frame, run.gen)
            guard case .translating = translations[id]?.phase else { return }
            translations[id]?.phase = .translated(to: run.to)
            holder(of: id).shell?.toast(DesktopTranslation.translated(to: run.to))
        }, done: { [weak self] fine in
            guard let self, translationRuns[id]?.gen == run.gen else { return }
            translationRuns[id]?.jobs.remove(job)
            guard !fine else { return }
            if case .translating = translations[id]?.phase { return failTranslation(id) }
            // What it couldn't do stays as it was.
            put(left.map { (texts[$0].id, nil) }, of: id, frame: frame, run.gen)
        })
        translationRuns[id]?.jobs.insert(job)
    }

    private func put(_ texts: [(Int, String?)], of id: UUID, frame: Int, _ gen: Int) {
        let list: [[Any]] = texts.map { [$0.0, $0.1 ?? NSNull()] }
        guard let data = try? JSONSerialization.data(withJSONObject: list) else { return }
        // It is a script: two characters JSON has and it hasn't.
        let json = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "\u{2028}", with: "\\u2028").replacingOccurrences(of: "\u{2029}", with: "\\u2029")
        tellEngine("evaluateFrame", id: id, text: "globalThis.__craTranslate?.put(\(gen),\(json))", n: frame)
    }

    private func endTranslation(_ id: UUID) {
        guard let run = translationRuns.removeValue(forKey: id) else { return }
        for job in run.jobs { translator.drop(job) }
    }

    private func failTranslation(_ id: UUID) {
        showOriginal(id)
        holder(of: id).shell?.toast(DesktopTranslation.failed)
    }

    private func showOriginal(_ id: UUID) {
        endTranslation(id)
        translations[id]?.phase = .original
        tellEngine("evaluateFrames", id: id, text: "globalThis.__craTranslate?.stop()")
        tellTranslateMenus([id])
    }

    /// Arc's Show Original.
    func revertTranslation(_ id: UUID) {
        guard let page = translations[id], !page.isOriginal else { return }
        showOriginal(id)
        holder(of: id).shell?.toast(DesktopTranslation.back(to: page.source))
    }

    func changeTranslateChoices(_ id: UUID, _ change: (inout DesktopTranslation.Choices) -> Void) {
        choose(id, change)
        tellTranslateMenus()
    }
}

// MARK: The window

extension Shell {
    /// The tabs on screen, whichever window is in use.
    var panesShown: [UUID] {
        little != nil ? [] : store.selectedTabID(in: store.focusedSpaceID(window: window), window: window).map(store.paneTabIDs) ?? []
    }

    /// The button of the tab's bar: none, or whether the page is translated.
    func translateButton(_ id: UUID) -> Bool? {
        guard let page = shared.translations[id] else { return nil }
        if case .translated = page.phase { return true }
        return !page.isOriginal || shared.translateOffer(id).button ? false : nil
    }

    var translateState: TranslateState? {
        var state = TranslateState()
        if little == nil, shownPeek == nil, let id = store.selectedTabID, let page = shared.translations[id], let on = translateButton(id) {
            let words = DesktopTranslation.words(page, target: target(of: id))
            (state.page, state.translated, state.line, state.narrow) = (id, on ? true : nil, words.line, words.narrow)
        }
        state.popover = translatePopover
        state.selection = selectionPopover
        return state.page == nil && state.popover == nil && state.selection == nil ? nil : state
    }

    private func target(of id: UUID) -> String {
        guard let page = shared.translations[id] else { return "en" }
        switch page.phase {
        case .translating(let to), .translated(let to): return to
        case .original: return shared.translateOffer(id).target ?? "en"
        }
    }

    private func progress(_ missing: [DesktopTranslation.Model]) -> (part: Double, text: String)? {
        guard let download = shared.translator.download, download.models == missing.map(\.id) else { return nil }
        return (Double(download.received) / Double(max(1, download.size)), L10n.tr("\(DesktopTranslation.size(download.received)) of \(DesktopTranslation.size(download.size))"))
    }

    private var translatePopover: TranslateState.Popover? {
        guard let ask = translateAsk, let page = shared.translations[ask.page] else { return nil }
        let field = ask.field ? true : nil
        if !ask.missing.isEmpty {
            let words = DesktopTranslation.consent(ask.missing)
            guard let progress = progress(ask.missing) else { return .init(page: ask.page, field: field, prompt: words.title, detail: words.detail, button: L10n.tr("Download"), options: [], asks: true) }
            return .init(page: ask.page, field: field, prompt: L10n.tr("Downloading languages…"), detail: progress.text, button: "", options: [], asks: true, progress: progress.part)
        }
        let to = target(of: ask.page), words = DesktopTranslation.words(page, target: to), choices = shared.translateChoices(ask.page), source = DesktopTranslation.name(page.source)
        let others = DesktopTranslation.languages(but: page.shows ?? to, from: page.source, catalog: shared.translator.catalog)
        return .init(page: ask.page, field: field, prompt: words.prompt, button: words.button, options: [
            [.init(action: "", title: L10n.tr("Choose Another Language"), under: others.map { .init(action: "to:\($0.code)", title: $0.title) }),
             .init(action: "always", title: L10n.tr("Always Translate \(source)"), on: choices.alwaysLanguages.contains(page.source) ? true : nil),
             .init(action: "never", title: L10n.tr("Never Translate \(source)"), on: choices.neverLanguages.contains(page.source) ? true : nil),
             .init(action: "neverSite", title: L10n.tr("Never Translate This Site"))],
            [.init(action: "settings", title: L10n.tr("Language Settings"))],
        ])
    }

    /// Opens or closes the popover of the page `id`: under its bar's button, or under the address.
    func showTranslate(_ id: UUID, field: Bool) {
        guard translateAsk?.page != id, translateButton(id) != nil else { return translateAsk = nil }
        siteControls = false
        translateAsk = .init(page: id, field: field)
    }

    /// The popover's Translate, a language of its menu, and the page's own menu. A language that isn't here is asked about first.
    func translate(_ id: UUID, to language: String?, always: String? = nil) {
        guard let page = shared.translations[id] else { return }
        let to = language ?? target(of: id)
        guard let missing = shared.translator.missing(from: page.source, to: to) else { return toast(DesktopTranslation.noModel) }
        guard missing.isEmpty else {
            let field = translateAsk?.field ?? (little == nil && shownPeek == nil && id == store.selectedTabID && !store.settings.showsBar(above: page.url))
            translateAsk = .init(page: id, field: field, missing: missing, to: to, always: always)
            return
        }
        translateAsk = nil
        if let always { shared.changeTranslateChoices(id) { $0.always(always, true) } }
        // Chosen by hand, it is the one offered next.
        if language != nil { shared.changeTranslateChoices(id) { $0.target = to } }
        shared.translate(id, to: to)
    }

    func translationLeft(_ id: UUID) {
        if translateAsk?.page == id { translateAsk = nil }
        if translateSelection?.page == id { closeSelection() }
    }

    private func download() {
        guard let ask = translateAsk, !ask.missing.isEmpty else { return }
        shared.translator.fetch(ask.missing) { [weak self] outcome in
            guard let self else { return }
            shared.tellTranslateMenus()
            guard outcome == .here else {
                if outcome == .failed { toast(L10n.tr("The languages couldn’t be downloaded. Try again later.")) }
                if translateAsk == ask { translateAsk = nil }
                return
            }
            // The popover was left: the page isn't translated behind the person's back.
            guard translateAsk == ask else { return }
            translate(ask.page, to: ask.to, always: ask.always)
        }
    }

    /// `title` done in the popover (of the page `id`, or the shown one), in the settings' list, or on a selection. From the
    /// engine: a page's language, its menu's Translate, a selection's, and what the translator said.
    func run(translate command: ShellCommand) -> Bool {
        switch command.do {
        case .pageLanguage: return shared.pageLanguage(command)
        case .translator: return shared.translator.told(command)
        case .translateText: return translateText(command)
        case .translatePage:
            guard let id = command.id else { return false }
            translate(id, to: nil)
            return true
        default: break
        }
        let title = command.title ?? "", translator = shared.translator
        guard !title.hasPrefix("list:") else { return run(translateList: String(title.dropFirst(5)), command) }
        guard !title.hasPrefix("selection:") else { return run(selection: String(title.dropFirst(10))) }
        if title == "close" {
            // The download goes on by itself, unless Cancel ends it.
            translateAsk = nil
            return true
        }
        guard let id = command.id ?? translateAsk?.page ?? store.selectedTabID, let page = shared.translations[id] else { return false }
        switch title {
        case "open": showTranslate(id, field: command.on == true)
        case "press":
            if let ask = translateAsk, !ask.missing.isEmpty { download() } else if page.shows != nil {
                translateAsk = nil
                shared.revertTranslation(id)
            } else { translate(id, to: nil) }
        case "cancel":
            translateAsk = nil
            translator.cancelDownload()
        case "always":
            let on = !shared.translateChoices(id).alwaysLanguages.contains(page.source)
            guard on, page.shows == nil else {
                shared.changeTranslateChoices(id) { $0.always(page.source, on) }
                translateAsk = nil
                break
            }
            translate(id, to: nil, always: page.source)
        case "never":
            shared.changeTranslateChoices(id) { $0.never(page.source, !$0.neverLanguages.contains(page.source)) }
            translateAsk = nil
        case "neverSite":
            guard let site = DesktopTranslation.site(page.url) else { return false }
            shared.changeTranslateChoices(id) { $0.never(site: site, true) }
            translateAsk = nil
        case "settings":
            translateAsk = nil
            open(settings: .privacy)
            showsTranslation = true
        default:
            guard title.hasPrefix("to:") else { return false }
            translate(id, to: String(title.dropFirst(3)))
        }
        return true
    }

    // MARK: Settings

    var translationSettings: DesktopTranslation.Settings? {
        guard settingsPage == .privacy, showsTranslation else { return nil }
        let translator = shared.translator
        return .init(installed: Array(translator.installed.values), choices: translator.choices(translateProfile, incognito: incognito), catalog: translator.catalog)
    }
    /// The space's.
    private var translateProfile: String? { store.profilePath(space: store.focusedSpaceID).map { URL(fileURLWithPath: $0).lastPathComponent } }

    private func run(translateList what: String, _ command: ShellCommand) -> Bool {
        let translator = shared.translator, value = command.text ?? "", on = command.on == true
        switch what {
        case "close": showsTranslation = false
        case "remove": translator.remove(language: value)
        case "always", "never":
            guard !on || translator.catalog.targets.contains(value) else { return false }
            translator.choose(translateProfile, incognito: incognito) { if what == "always" { $0.always(value, on) } else { $0.never(value, on) } }
        case "site": translator.choose(translateProfile, incognito: incognito) { $0.never(site: value, on) }
        default: return false
        }
        shared.tellTranslateMenus()
        return true
    }

    // MARK: Selected text

    /// `text`, selected on the page `id` at (`x`, `y`), `width` by `height`, in a page of `screen`; `title`: its language, when it can be told.
    private func translateText(_ command: ShellCommand) -> Bool {
        guard let page = command.id, let text = command.text.flatMap(SelectionTranslation.trimmedText), let x = command.x, let y = command.y, let size = command.screen, size.count == 2 else { return false }
        // SelectionTranslation counts from the bottom, as AppKit does.
        let rect = SelectionTranslation.appKitRect(fromPageRect: CGRect(x: x, y: y, width: max(1, command.width ?? 1), height: max(1, command.height ?? 1)), viewHeight: size[1])
        guard let anchor = SelectionTranslation.anchor(selection: rect, in: CGRect(x: 0, y: 0, width: size[0], height: size[1])) else { return false }
        closeSelection()
        selections += 1
        let reads = DesktopTexts.preferred, catalog = shared.translator.catalog
        var asked = TranslateSelection(n: selections, page: page, text: text, anchor: anchor)
        asked.anchor.rect.origin.y = size[1] - anchor.rect.midY
        asked.anchor.rect.origin.x = anchor.rect.midX
        switch DesktopTranslation.selection(detected: command.title, page: shared.translations[page]?.source, reads: reads, choices: .init(), catalog: catalog) {
        case .alreadyIn(let code): asked.answer = .alreadyIn(code)
        case .unknownLanguage: asked.answer = .unknownLanguage
        case .translate(let from):
            (asked.from, asked.to) = (from, DesktopTranslation.selectionTarget(reads: reads, catalog: catalog))
            asked.missing = shared.translator.missing(from: from, to: asked.to) ?? []
        }
        translateSelection = asked
        if asked.answer == nil, asked.missing.isEmpty { translateSelected() }
        return true
    }

    private func translateSelected() {
        guard let asked = translateSelection, let route = shared.translator.catalog.route(from: asked.from, to: asked.to) else { return }
        // Its lines, each as the translator reads it.
        let lines = asked.text.split(separator: "\n", omittingEmptySubsequences: false).map { $0.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;") }
        let said = lines.indices.filter { !lines[$0].allSatisfy(\.isWhitespace) }
        var out = lines
        let job = shared.translator.translate(said.map { lines[$0] }, through: route, progress: { done in
            for (n, text) in done where said.indices.contains(n) { out[said[n]] = text }
        }, done: { [weak self] fine in
            guard let self, translateSelection?.n == asked.n else { return }
            let text = out.joined(separator: "\n").replacingOccurrences(of: "&lt;", with: "<").replacingOccurrences(of: "&gt;", with: ">").replacingOccurrences(of: "&nbsp;", with: "\u{a0}").replacingOccurrences(of: "&amp;", with: "&")
            translateSelection?.answer = fine ? .translated(text) : .failed
            translateSelection?.job = nil
        })
        translateSelection?.job = job
    }

    private var selectionPopover: TranslateState.Selection? {
        guard let asked = translateSelection else { return nil }
        var state = TranslateState.Selection(page: asked.page, x: asked.anchor.rect.minX, y: asked.anchor.rect.minY, side: asked.anchor.side)
        switch asked.answer {
        case .translated(let text)?: state.text = text
        case .alreadyIn(let code)?: state.note = L10n.tr("This text is already in \(DesktopTranslation.name(code)).")
        case let other?: state.note = other.note()
        case nil where asked.missing.isEmpty: state.note = L10n.tr("Translating…")
        case nil:
            if let progress = progress(asked.missing) { (state.note, state.progress) = (progress.text, progress.part) } else {
                let words = DesktopTranslation.consent(asked.missing)
                (state.asks, state.note) = (words.title, words.detail)
            }
        }
        return state
    }

    private func run(selection what: String) -> Bool {
        guard let asked = translateSelection else { return false }
        switch what {
        case "copy":
            guard case .translated(let text) = asked.answer else { return false }
            order("copy", text: text)
            closeSelection()
        case "download":
            shared.translator.fetch(asked.missing) { [weak self] outcome in
                guard let self, translateSelection?.n == asked.n else { return }
                translateSelection?.missing = []
                if outcome == .here { translateSelected() } else { translateSelection?.answer = .failed }
                shared.tellTranslateMenus()
            }
        case "close": closeSelection()
        default: return false
        }
        return true
    }

    private func closeSelection() {
        if let job = translateSelection?.job { shared.translator.drop(job) }
        translateSelection = nil
    }
}
