import CraCore
import CraEngine
import Foundation

// Boosts: the Mac's own store (BoostStore) and models, on the pages through PageStyle; the editor beside the page
// (BoostEditorController), its Zap and its picker (MainWindowController+Extensions), and BoostInstall.

/// The editor in this window, while it is open.
struct BoostState: Encodable {
    /// The picker's menu, where the page was clicked in the panes' area.
    struct Pick: Encodable, Equatable {
        struct Row: Encodable, Equatable { var action: String; var title: String; var off: Bool }
        var x: Double
        var y: Double
        var rows: [Row]
    }
    var editor: DesktopBoostEditor.State
    /// The bar under the page while Zap is on.
    var shelf: DesktopZapShelf?
    var pick: Pick?
}

extension Shared {
    /// AppDelegate's: each page on a boosted site gets its boosts; an edit shows at once.
    func startBoosts() {
        CraEngineRuntime.asks = { [weak self] id, script, done in MainActor.assumeIsolated { self?.await(script, on: id, done) } }
        BrowserManager.boostFor = { [weak self] url, _ in
            guard let self, store.settings.boostsEnabled else { return nil }
            return DesktopBoosts.page(url, BoostStore.shared.boosts, previewing: BoostStore.shared.previewing, engineTints: true)
        }
        BoostStore.changed = { [weak self] host, scripts in
            for page in self.map({ Array($0.pages.values) }) ?? [] { page.style.reapplyBoost(to: page.browser, host: host, scripts: scripts) }
        }
        watch({ $0.store.settings.boostsEnabled }, last: store.settings.boostsEnabled) { [weak self] _ in
            for page in self.map({ Array($0.pages.values) }) ?? [] { page.style.applyBoost(to: page.browser) }
        }
    }

    // MARK: A page's answers

    /// What `expression` gives on the page, in Cra's world.
    func ask(_ page: UUID, _ expression: String, _ then: @escaping (String) -> Void) {
        tellEngine("evaluate", id: page, text: "(()=>{try{return String(\(expression))}catch{return ''}})()", title: awaits(then))
    }

    /// The number an order's answer comes back with.
    func awaits(_ then: @escaping (String) -> Void) -> String {
        asked += 1
        asks[asked] = then
        // A page that went answers nothing.
        if asks.count > 256, let oldest = asks.keys.min() { asks[oldest] = nil }
        return "\(asked)"
    }

    /// From the engine.
    func answered(_ command: ShellCommand) -> Bool {
        guard let n = command.title.flatMap({ Int($0) }), let then = asks.removeValue(forKey: n) else { return false }
        if let text = command.text { then(text) }
        return true
    }

    /// The same for a script that gives a promise (PageStyle's look at the page's background, five seconds at most).
    private func await(_ script: String, on page: UUID, _ done: @escaping (String) -> Void) {
        asked += 1
        let kept = "window.__craAnswer\(asked)"
        tellEngine("evaluate", id: page, text: "Promise.resolve(\(script)).then(v=>{\(kept)=String(v)})")
        Task { @MainActor [weak self] in
            var found = false
            for _ in 0..<40 where !found {
                try? await Task.sleep(for: .milliseconds(150))
                self?.ask(page, "\(kept)||''") { if !found, !$0.isEmpty { found = true; done($0) } }
            }
        }
    }
}

extension Shell {
    /// A page that takes a boost, with Boosts on: a website's, and no Peek, as the editor works on the tab's.
    var canBoost: Bool { little == nil && shownPeek == nil && store.settings.boostsEnabled && BoostStore.canBoost(shownURL) }

    /// The address field's button is Arc's boosted one.
    var isBoosted: Bool { store.settings.boostsEnabled && BoostSparks.lit(url: shownURL, boosts: BoostStore.shared.boosts, isBuiltIn: BuiltInBoosts.isBuiltIn) }

    var boostState: BoostState? {
        guard let boost else { return nil }
        let theme = store.focusedSpace.theme.resolved(systemDark: shownDark)
        return .init(editor: boost.state, shelf: boost.zapping ? DesktopZapShelf(theme: theme, toolbar: boostPage.flatMap { pageNavs[$0]?.colour }) : nil, pick: boostPick?.menu)
    }

    /// New Boost: a new one for the open site, in the editor beside the page; with an id, that boost.
    func openBoost(_ id: UUID? = nil) {
        guard little == nil, let url = store.selectedTabID.flatMap({ store.item($0)?.tab?.url }),
              let next = id.flatMap(BoostStore.shared.boost) ?? BoostStore.shared.newBoost(for: url) else { return toast(L10n.tr("Boosts Work on Websites")) }
        siteControls = false
        for shell in shared.windows.values where shell !== self { shell.closeBoost() }
        // Opening the same boost again isn't closing it.
        closeBoost(finished: boost?.boost.id != next.id)
        boost = DesktopBoostEditor(next)
        BoostStore.shared.editorOpened(next.id)
    }

    func closeBoost(finished: Bool = true) {
        guard let id = boost?.boost.id else { return }
        endBoostTool()
        boost = nil
        if finished { BoostStore.shared.editorClosed(id) }
    }

    /// Runs `edit` on the open editor; what it changed goes to the store, and the page.
    @discardableResult
    private func editBoost(_ edit: (inout DesktopBoostEditor) -> Bool) -> Bool {
        guard var now = boost else { return false }
        let was = now.boost
        guard edit(&now) else { return false }
        boost = now
        if now.boost != was { BoostStore.shared.edit(now.boost) }
        return true
    }

    func share(_ boost: Boost) {
        let shared = DesktopBoosts.share(boost)
        if let link = shared.link { order("copy", text: link) }
        toast(shared.toast)
    }

    /// `title` done to the boost `id` (its row in the Library, the Site Control Center's), or to the open editor.
    func run(boost command: ShellCommand) -> Bool {
        guard let action = command.title else { return false }
        if let id = command.id {
            guard var kept = BoostStore.shared.boost(id) else { return false }
            let own = !BuiltInBoosts.isBuiltIn(id)
            switch action {
            case "toggle": BoostStore.shared.setEnabled(id, !kept.enabled)
            case "edit" where own: openBoost(id)
            case "delete" where own: BoostStore.shared.delete(id)
            case "share" where own: share(kept)
            case "rename" where own:
                let name = command.url?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !name.isEmpty, name != kept.name else { return true }
                kept.name = name
                BoostStore.shared.update(kept)
            // BoostRowCell's click.
            case "visit":
                store.createTab(url: "https://\(kept.host)/", select: true)
                leaveLibrary()
            default: return false
            }
            return true
        }
        guard let now = boost else { return false }
        switch action {
        case "close": closeBoost()
        case "askRename":
            ask(.renameBoost(now.boost.name)) { [weak self] n, name in if n == 0 { self?.editBoost { $0.edit("rename", text: name) } } }
        case "askDelete":
            ask(.deleteBoost(host: now.boost.host)) { [weak self] n, _ in
                guard n == 0 else { return }
                BoostStore.shared.delete(now.boost.id)
                self?.closeBoost()
            }
        case "share": share(now.boost)
        case "all": openLibrary(.boosts, toggle: false)
        case "zap":
            boost?.zapping(!now.zapping)
            startBoostTool()
        case "pick":
            boost?.picking(!now.picking)
            startBoostTool()
        case "code":
            boost?.show(code: command.on == true)
            if now.picking, boost?.picking == false { startBoostTool() }
        case "script": boost?.show(js: command.on == true)
        // A shelf cell under the pointer.
        case "dim": if let page = boostPage { shared.tellEngine("evaluate", id: page, text: BoostZap.dimExpression(command.on == true)) }
        case "devTools":
            order("devTools", id: store.selectedTabID)
            boost?.devTools.toggle()
        case "reload": order("reload", id: store.selectedTabID)
        // The picker's menu: a row, or none.
        case "picked":
            guard let pick = boostPick?.pick else { return false }
            boostPick = nil
            if let page = boostPage { shared.tellEngine("evaluate", id: page, text: BoostPicker.resumeExpression) }
            guard let action = command.url.flatMap(BoostPicker.Action.init), action.isEnabled(for: pick) else { return true }
            let selector = action.selector(for: pick)
            if action == .zapRelated { editBoost { $0.zap([selector]); return true } } else { order("copy", text: selector) }
        // Arc says the size it picked (#2320).
        case "shuffle", "size", "nextSize":
            guard editBoost({ $0.edit(action, n: command.n) }), let boost else { return false }
            if boost.boost.textScale != now.boost.textScale { toast(boost.sizeLabel) }
        default:
            return editBoost { $0.edit(action, text: command.url, n: command.n, x: command.x, y: command.y) }
        }
        return true
    }

    // MARK: Zap and the picker

    private func endBoostTool() {
        boostTurn += 1
        boostPick = nil
        guard let page = boostPage else { return }
        for stop in [BoostZap.stopExpression, BoostPicker.stopExpression] { shared.tellEngine("evaluate", id: page, text: stop) }
        boostPage = nil
    }

    /// The page the one that is on works on. Its script goes in again after a navigation, then answers what it took.
    private func startBoostTool() {
        endBoostTool()
        guard let boost, boost.zapping || boost.picking, let page = store.selectedTabID else { return }
        boostPage = page
        let zapping = boost.zapping, turn = boostTurn, script = zapping ? BoostZap.script : BoostPicker.script
        shared.tellEngine("evaluate", id: page, text: script)
        Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(for: .milliseconds(150))
                guard let self, self.boostTurn == turn else { return }
                // It belongs to the page it started on.
                guard self.within({ self.store.selectedTabID }) == page else {
                    self.endBoostTool()
                    if zapping { self.boost?.zapping(false) } else { self.boost?.picking(false) }
                    return
                }
                guard self.boostPick == nil else { continue }
                self.shared.tellEngine("evaluate", id: page, text: script)
                self.shared.ask(page, zapping ? BoostZap.takeExpression : BoostPicker.takeExpression) { [weak self] said in
                    guard let self, self.boostTurn == turn else { return }
                    if zapping {
                        let taken = BoostZap.parseTaken(said)
                        if !taken.isEmpty { self.editBoost { $0.zap(taken); return true } }
                    } else if self.boostPick == nil, let pick = BoostPicker.parse(said) { self.offer(pick, on: page) }
                }
            }
        }
    }

    private func offer(_ pick: BoostPicker.Pick, on page: UUID) {
        let pane = panesState?.panes.first { $0.id == page }
        let at = pick.point(inViewWidth: pane.map { Double($0.frame.width) } ?? paneArea.map { Double($0.width) } ?? pick.viewportWidth)
        boostPick = (pick, .init(x: Double(at.x) + (pane.map { Double($0.frame.x) } ?? 0), y: Double(at.y) + (pane.map { Double($0.frame.y) + ($0.bar == nil ? 0 : 32) } ?? 0),
                                 rows: BoostPicker.Action.allCases.map { .init(action: $0.rawValue, title: $0.title, off: !$0.isEnabled(for: pick)) }))
    }

    // MARK: BoostInstall

    /// A `cra-boost:` link: asked about first, one question at a time.
    func offerBoost(_ link: String) {
        let offer = DesktopBoosts.offer(link, boosts: BoostStore.shared.boosts, boostsOn: store.settings.boostsEnabled)
        ask(offer.dialog) { [weak self] n, _ in
            guard n == 0, let boost = offer.boost else { return }
            BoostStore.shared.add(boost)
            self?.store.settings.boostsEnabled = true
            self?.toast(L10n.tr("Boost Added"))
        }
    }
}
