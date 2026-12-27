#if !canImport(Darwin)
import AppKit
import CraCore
import CraEngine
import Foundation

// The agents' server (Services/MCPServer.swift) in the shell: its start and its passes, what the engine says of the pages it
// drives (cra_desktop/agents.cc), a page handed to the person, and the header rules' banner.

/// The amber line over a page whose request headers an agent changes (UI/Windows/HeaderOverrideBanner.swift).
struct HeaderBannerState: Encodable, Equatable {
    var page: UUID
    /// Its words at each width (BrowserHeaders.BannerLayoutTier): whole, without Dismiss's word, without either's.
    var texts: [String]
    var tip: String
    var paused: Bool
    var conflict: Bool
    /// Only the thin line is left of it.
    var small: Bool
}

/// The line over a page an agent handed over (LittleHandoffBannerView).
struct HandoffBannerState: Encodable, Equatable {
    var origin: String
    var warning: String
    var reason: String?
    var tip: String
    var button: String?
    var buttonTip: String?
    var prominent: Bool
}

extension Shared {
    /// AppDelegate: MCPServer.shared.start, and its part of each minute's pass.
    func startAgents() {
        MCPBrand.name = "Yor"
        BrowserWire.orders = { [weak self] id, what, text, n, profile in
            self?.tellEngine("agent", id: id, text: text, title: what, n: n, profile: profile)
        }
        launchedByAgent = ProcessInfo.processInfo.environment[MCPAgentLaunch.environmentKey] == "1"
        NSWorkspace.reveals = { files in MainActor.assumeIsolated { Shared.running?.reveal(files) } }
        MCPServer.shared.start(app: agentsApp)
        agentsPass()
    }

    /// The person does something here: a browser an agent opened is theirs from now on (MCPAutoQuit).
    func agentsSee(_ how: String) {
        guard launchedByAgent else { return }
        launchedByAgent = false
        MCPServer.shared.userActed(how)
        tellEngine("agent", id: UUID(), title: "seen")
    }

    private func agentsPass() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(60))
            guard let self, Shared.running === self else { return }
            let server = MCPServer.shared, now = agentsApp.composition.clock.now
            server.expireDueSessions(now: now)
            server.sweepIdleAgentTabs(now: now)
            server.sweepForMemoryPressure(pressure == .critical ? .critical : pressure == .warning ? .warning : .normal,
                                          enabled: store.settings.tabSleepOnMemoryPressure, now: now)
            agentsPass()
        }
    }

    func stopAgents() {
        MCPServer.shared.stop()
        MCPServer.shared.flushSaves()
    }

    /// What the engine says of any tab's page, for whoever has its DevTools.
    func agentsHeard(_ command: ShellCommand) {
        // The window an agent's helper opened is put away until the person brings it out.
        if command.do == .activateWindow { agentsSee("its window") }
        guard let id = command.id else { return }
        switch command.do {
        case .pageNav: pages[id]?.browser.wire.isLoading = command.on == true
        case .pageChanged:
            if let title = command.title { pages[id]?.browser.wire.title = title }
            if let url = command.url, !url.isEmpty { handoffs[id]?.moved(to: url) }
        case .pageCommitted:
            pages[id]?.browser.wire.hasCommittedLoad = true
            pages[id]?.browser.mainDocumentCommitted()
        case .pageGone:
            pages[id]?.browser.wire.gone(id)
            (agentOpeners[id], agentZoom[id]) = (nil, nil)
            agentOpeners = agentOpeners.filter { $0.value != id }
        default: break
        }
    }

    /// A download of a tab's page, for the agent that looks for what its click did (MCPServer.noteDownload).
    func agentsHear(download id: UInt32, state: String, first: Bool, from tab: UUID?) {
        let now: MCPDownloadObservation.State = switch state { case "complete": .complete; case "cancelled": .cancelled; case "failed": .interrupted; case "removed": .removed; default: .inProgress }
        // One that goes on after it had failed is known, and no longer kept here.
        let resumed = now == .inProgress && !first && agentDownloads[id] == nil
        if let tab, first || resumed { agentDownloads[id] = tab }
        guard let tab = agentDownloads[id], let page = pages[tab]?.browser, !page.isIncognito else { return }
        if now != .inProgress { agentDownloads[id] = nil }
        // The rest of its progress is no news to an agent.
        guard first || resumed || now != .inProgress else { return }
        MCPServer.shared.noteDownload(id: id, state: now, firstReport: first, tabID: tab, browser: page)
    }

    /// {"do":"agentPage"}: `title` of the page `id`, a tab's or an agent's own.
    func agentPage(_ command: ShellCommand) -> Bool {
        guard let id = command.id else { return command.title == "ready" }
        // A page an agent handed over is in a window too, which knows it as one of its own: the agent's calls are the agent's.
        let page = BrowserWire.agent(id) ?? pages[id]?.browser
        switch command.title {
        case "said": page?.wire.heard(command.text ?? "")
        case "created": page?.wire.isCreated = true
        case "committed":
            guard let page else { return false }
            page.currentURL = command.url ?? ""
            page.wire.hasCommittedLoad = true
        case "loading": page?.wire.isLoading = command.on == true
        case "named": page?.wire.title = command.text ?? ""
        case "zoom": agentZoom[id] = command.x
        case "download":
            let state: CraDownloadInfo.State = switch command.state { case "complete": .complete; case "cancelled": .cancelled; case "interrupted": .interrupted; default: .inProgress }
            page?.wire.downloaded(.init(state: state, receivedBytes: Int64(command.x ?? 0), totalBytes: Int64(command.y ?? 0), suggestedName: command.text ?? ""), ready: state != .inProgress)
        case "tab": agentAnswers.removeValue(forKey: id)?(command.n.map(String.init), nil)
        case "headers": agentAnswers.removeValue(forKey: id)?(command.on == true ? "" : nil, command.text)
        case "picture": AgentPictures.shared.answered(id, command.text)
        // Its process or its profile went: the server finds it closed.
        case "gone": if BrowserWire.agent(id) != nil { page?.wire.gone() }
        default: return false
        }
        return true
    }

    /// Shows files in their folder.
    func reveal(_ files: [URL]) { for file in files.prefix(3) { tellEngine("agent", id: UUID(), text: file.path, title: "reveal") } }

    /// Asks the engine; its answer comes to `agentPage`.
    func askEngine(_ what: String, id: UUID, text: String? = nil, profile: String? = nil, limit: TimeInterval) async -> (value: String?, error: String?)? {
        await withCheckedContinuation { done in
            agentAnswers[id] = { done.resume(returning: ($0, $1)) }
            tellEngine("agent", id: id, text: text, title: what, profile: profile)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(limit))
                if self?.agentAnswers.removeValue(forKey: id) != nil { done.resume(returning: nil) }
            }
        }
    }
}

// MARK: Header rules

/// What the Mac's helper extension does for BrowserHeadersService: here the engine sets each profile's session rules itself.
extension ChromiumFilterLists {
    struct TabTarget { let tabID: Int, clientID: Int }
    enum HeaderApplyOutcome: Sendable, Equatable { case applied, superseded, failed(String?), timedOut }

    /// Each profile's number, by its folder, and those with rules now.
    @MainActor private static var folders: [String] = [], given: Set<Int> = [], turns = 0

    @MainActor static func probeTabTarget(for browser: CraBrowser, timeout: TimeInterval = 2) async -> TabTarget? {
        guard let shared = Shared.running else { return nil }
        if browser.wire.tabNumber == nil {
            // An id of the question's own would name no page.
            guard let answer = await shared.askEngine("tab", id: browser.id, limit: timeout), let n = answer.value.flatMap(Int.init) else { return nil }
            browser.wire.tabNumber = n
        }
        guard let tab = browser.wire.tabNumber, tab > 0 else { return nil }
        let folder = browser.profilePath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "Default"
        if !folders.contains(folder) { folders.append(folder) }
        return TabTarget(tabID: tab, clientID: folders.firstIndex(of: folder) ?? 0)
    }
    @MainActor static func hasLiveCachedTab(for browser: CraBrowser) -> Bool { !browser.isClosed && browser.wire.tabNumber != nil }

    @MainActor static func pushHeaderRules(byClient: [Int: [BrowserHeaders.DNRModifyHeadersRule]], keepSentinel: Bool, timeout: TimeInterval) async -> HeaderApplyOutcome {
        guard let shared = Shared.running else { return .failed(nil) }
        turns += 1
        let mine = turns
        for client in given.union(byClient.keys).sorted() where folders.indices.contains(client) {
            let rules = byClient[client] ?? []
            guard let text = try? String(decoding: JSONEncoder().encode(rules), as: UTF8.self) else { return .failed(nil) }
            guard let answer = await shared.askEngine("headers", id: UUID(), text: text, profile: folders[client], limit: timeout) else { return .timedOut }
            guard mine == turns else { return .superseded }
            guard answer.value != nil else { return .failed(answer.error) }
            if rules.isEmpty { given.remove(client) } else { given.insert(client) }
        }
        return .applied
    }

    // The Mac's wakes its extension, and hears of one that came back; the engine needs neither.
    static func setHeaderRulesExpected(_ on: Bool) {}
    static func setOnHeaderBridgeClientConnected(_ then: (@Sendable () -> Void)?) {}
    /// Session rules end with the program.
    static func stopHeaderBridge() {}
}

/// The extensions of a profile, for what may change the same headers: the Mac's store, over what the engine listed.
@MainActor
enum ExtensionStore {
    struct Entry { let name: String, url: URL }
    struct Entries {
        @MainActor func entries(inProfile folder: String, incognito: Bool) -> [Entry] {
            guard let list = Shared.running?.extensionList else { return [] }
            return list.ids(in: folder).compactMap { list.one($0, in: folder) }.filter { $0.on }.compactMap { one in
                if let own = one.folder, !own.isEmpty { return Entry(name: one.name, url: URL(fileURLWithPath: own)) }
                let all = AppPaths.chromiumCache.appendingPathComponent("\(folder)/Extensions/\(one.id)", isDirectory: true)
                let version = (try? FileManager.default.contentsOfDirectory(atPath: all.path))?.first { $0.hasPrefix(one.version) }
                return version.map { Entry(name: one.name, url: all.appendingPathComponent($0)) }
            }
        }
    }
    static let shared = Entries()
}

extension Shell {
    /// Over each page shown whose headers an agent changes (MainWindowController.syncHeaderOverrideBanners).
    var headerBanners: [HeaderBannerState]? {
        let service = BrowserHeadersService.shared
        guard service.hasActiveRules, !incognito else { return nil }
        let pages = little == nil ? store.selectedTabID.map(store.paneTabIDs) ?? [] : littlePage.map { [$0.id] } ?? []
        let banners = pages.compactMap { page -> HeaderBannerState? in
            service.bannerSummary(forTab: page).map { said in
                .init(page: page, texts: [.full, .compactDismiss, .compactAll].map(said.bannerText), tip: said.bannerToolTip, paused: said.isPaused,
                      conflict: said.hasConflict && !said.isPaused, small: service.isBannerDismissed(for: said.ownerIDs))
            }
        }
        return banners.isEmpty ? nil : banners
    }

    /// {"do":"agents"}: `title` pressed, on the page or card `id`.
    func run(agents command: ShellCommand) -> Bool {
        let server = MCPServer.shared, headers = BrowserHeadersService.shared
        let owners = command.id.flatMap { headers.bannerSummary(forTab: $0)?.ownerIDs }
        switch command.title {
        case "takeOver": return agents.pills.pill(over: command.id)?.takeOverIfUp() == true
        case "hide": agents.pills.pill(over: command.id)?.pressClose()
        case "open": agents.pills.pill(over: command.id)?.open()
        case "hover": agents.pills.pill(over: command.id)?.hover(command.on == true)
        case "card":
            guard let id = command.id, store.item(id) != nil else { return false }
            store.selectTab(id)
        case "cardHandoff": if let id = command.id { server.openHandoffWindow(tab: id) }
        case "cardTakeOver": if let id = command.id { server.takeOver(windowless: id) }
        case "return": if let page = littlePage { shared.handoffs[page.id]?.returnHandoffToAgent() }
        case "headersPause": headers.togglePause(owners: owners)
        case "headersAbort": headers.abortFromBanner(owners: owners)
        case "headersDismiss": headers.dismissBanner(owners: owners)
        case "headersExpand": headers.expandBanner(owners: owners)
        default: return run(agentSettings: command)
        }
        return true
    }
}

// MARK: A page handed to the person

/// Services/MCPServer+Handoff.swift's.
@MainActor
struct AgentHandoffSession {
    let tabID: UUID
    let handoffID: UUID
    let agentName: String
    let reason: String?
    var url: String
    var waiterState: MCPHandoffWaiterState
    let onReturn: (CraBrowser) -> Void
    let onCancel: () -> Void
    let onPromote: () -> Void
    let onTakeOver: () -> Void
    let onURLChange: (String) -> Void
}

/// LittleWindowController with an agent's page: a Little Window that opens once the person asks to see it.
@MainActor
final class LittleWindowController {
    private unowned let shared: Shared
    private let browser: CraBrowser, space: UUID?
    private var handoff: AgentHandoffSession?
    private var window: UUID?

    init(_ shared: Shared, _ browser: CraBrowser, _ handoff: AgentHandoffSession, space: UUID?) {
        (self.shared, self.browser, self.handoff, self.space) = (shared, browser, handoff, space)
    }
    private var shell: Shell? { window.flatMap { shared.windows[$0] } }

    var banner: HandoffBannerState? {
        handoff.map { MCPHandoffBanner.presentation(agentName: $0.agentName, url: $0.url, reason: $0.reason, waiterState: $0.waiterState) }.map {
            .init(origin: $0.origin, warning: $0.warningText, reason: $0.quotedReason, tip: $0.bannerToolTip, button: $0.buttonVisible ? $0.buttonTitle : nil,
                  buttonTip: $0.buttonToolTip, prominent: $0.buttonProminent)
        }
    }

    func showHandoffWindow() {
        guard handoff != nil, let source = shared.current else { return }
        if let shell { return shared.bring(shell.window, from: source) }
        window = shared.openHandoff(browser, space: space, from: source)
    }
    func updateHandoffWaiterState(_ state: MCPHandoffWaiterState) {
        guard handoff?.waiterState != state else { return }
        handoff?.waiterState = state
        shared.publish()
    }
    func moved(to url: String) {
        guard let was = handoff?.url, was != url else { return }
        handoff?.url = url
        browser.currentURL = url
        handoff?.onURLChange(url)
    }

    /// The page goes back out of sight, as it is, before its window goes.
    func returnHandoffToAgent() {
        guard let told = handoff else { return }
        forget()
        if shell != nil { shared.tellEngine("agent", id: browser.id, title: "back") }
        leave()
        shared.pages[browser.id] = nil
        told.onReturn(browser)
    }
    func cancelHandoffFromAgentOrRevoke() {
        forget()
        leave()
    }
    /// Its window was closed by the person.
    func windowClosed() {
        window = nil
        guard let told = handoff else { return }
        forget()
        told.onCancel()
        browser.close()
    }
    func closeWindow() { if shell == nil { windowClosed() } else { shell?.closeLittle() } }
    /// Open in a space: a tab of the person's from now on.
    func promoted() {
        guard let told = handoff else { return }
        forget()
        shared.tellEngine("agent", id: browser.id, title: "user")
        BrowserWire.drop(browser)
        told.onPromote()
    }
    func promote(to space: UUID?) { shell?.promote(to: space) }
    func takeOverHandoff() -> Bool {
        guard let told = handoff else { return false }
        handoff = nil
        told.onTakeOver()
        return true
    }
    var debugHandoffBannerSummary: String { banner.map { "origin=\($0.origin) button=\($0.button ?? "none")" } ?? "none" }

    private func forget() {
        handoff = nil
        shared.handoffs[browser.id] = nil
    }
    private func leave() {
        guard let shell else { return }
        shell.littlePage = nil
        window = nil
        shell.closeLittle()
    }
}

extension Shared {
    /// A Little Window for a page there is already: the engine puts it in, by its id (agents.cc).
    func openHandoff(_ browser: CraBrowser, space: UUID?, from source: Shell) -> UUID {
        let id = UUID(), little = DesktopLittle(space: space, card: false, dark: systemDark, now: Date())
        let room = source.screen ?? windows.values.compactMap(\.screen).first ?? CGRect(origin: .zero, size: DesktopLittle.defaultSize)
        let place = little.place(size: DesktopLittle.size(saved: store.prefs.littleWindowSize), screen: room, others: littles.count)
        let folder = browser.profilePath.map { URL(fileURLWithPath: $0).lastPathComponent }
        littlesComing[id] = LittleStart(little: little, page: PeekPage(id: browser.id, url: browser.currentURL, profile: folder), place: place,
                                        profile: space.flatMap { store.profileID(space: $0) })
        ask(for: id, in: source.window)
        return id
    }
}
#endif
