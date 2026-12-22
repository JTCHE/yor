#if !canImport(Darwin)
import CraCore
import CraEngine
import Foundation
import Observation

/// What a window draws of its agents (UI/Windows/AgentPill.swift, AgentFace.swift and AgentGlow.swift).
struct AgentsState: Encodable, Equatable {
    struct Pill: Encodable, Equatable {
        /// The page it is over; none: the window's one pill, over all of them.
        var page: UUID?
        var text: String
        /// Only the agent's face: the tab isn't the one looked at.
        var face: Bool
        var title = L10n.tr("Take Over")
        var keys = ["Ctrl", "."]
    }
    struct Cursor: Encodable, Equatable {
        var page: UUID
        /// In the page's CSS pixels, `zoom` of the window's to one.
        var x: Double
        var y: Double
        var zoom: Double
        /// How long it takes there, in milliseconds.
        var ms: Double
        /// Where its eyes look, and whether the page scrolls that way under it.
        var look: [Double]
        var scrolls = 0
        var presses = 0
        /// Goes up as it comes back after a while.
        var turn = 0
    }
    var pills: [Pill] = []
    var cursors: [Cursor] = []
    /// The page that glows at its edges, how strongly between steps and at one, and the steps so far.
    var glow: Glow?
    struct Glow: Encodable, Equatable { var page: UUID; var steps: Int }
    /// The tabs whose row wears the face, the row's own mark, and the spaces whose icon wears it.
    var faces: [UUID] = []
    var mark: String?
    var spaces: [Space] = []
    struct Space: Encodable, Equatable { var id: UUID; var tip: String }
    /// Its cards in the player's stack, the oldest first.
    var cards: [Card] = []
    struct Card: Encodable, Equatable {
        var tab: UUID
        var text: String
        /// What a click does: "open", "handoff" or "takeOver" (a menu).
        var click: String
    }
}

/// One pill: its words, how long they hold, and when it goes.
@MainActor
@Observable
final class AgentPill {
    private(set) var words = MCPAgentPresence.PillWords()
    private(set) var look = MCPAgentPresence.PillLook.full
    private(set) var up = false
    /// Its tab isn't on screen: the words and the time are kept.
    private(set) var parked = false
    @ObservationIgnored private var opened = false
    @ObservationIgnored private var hovered = false
    @ObservationIgnored private var lingers: TimeInterval = 10
    @ObservationIgnored private var takeOver: (() -> Void)?
    @ObservationIgnored private var close: (() -> Void)?
    @ObservationIgnored private var hides = 0
    @ObservationIgnored private var waits = 0
    @ObservationIgnored var session: UUID?
    @ObservationIgnored var onGone: ((_ tookOver: Bool) -> Void)?

    var text: String { words.text }
    var isDrawn: Bool { up && !parked }
    var isUp: Bool { isDrawn && takeOver != nil }
    var shownLook: MCPAgentPresence.PillLook? { isDrawn ? look : nil }
    private var clock: TimeInterval { ProcessInfo.processInfo.systemUptime }

    func show(_ text: String, drawn: Bool = true, tabWatched: Bool = true, lingers: TimeInterval, takeOver: @escaping () -> Void, close: @escaping () -> Void) {
        (self.takeOver, self.close, self.lingers) = (takeOver, close, lingers)
        defer { hideLater() }
        guard drawn else {
            waits += 1
            (words, up, parked) = (.init(text, at: clock), true, true)
            return
        }
        let first = !isDrawn
        if first { opened = false }
        look = MCPAgentPresence.pillLook(tabWatched: tabWatched, opened: opened)
        (up, parked) = (true, false)
        if first {
            waits += 1
            words = .init(text, at: clock)
            CraLog.note("mcp pill shows: \(text)")
        } else { say(words.step(text, at: clock)) }
    }

    /// New words now, or once those there have been up long enough (PillWords).
    private func say(_ wait: TimeInterval?) {
        waits += 1
        guard let wait, wait > 0 else { return }
        let mine = waits
        after(wait) { pill in
            guard pill.waits == mine, pill.isDrawn else { return }
            _ = pill.words.due(at: pill.clock)
        }
    }

    func away() {
        guard isDrawn else { return }
        waits += 1
        (parked, hovered) = (true, false)
        hideLater()
    }
    func back() {
        guard up, parked, !text.isEmpty, takeOver != nil else { return }
        (parked, words) = (false, .init(text, at: clock))
    }
    func stay(lingers: TimeInterval) {
        guard isDrawn else { return }
        self.lingers = lingers
        hideLater()
    }
    func follow(_ wanted: MCPAgentPresence.PillLook, step: AgentPills.Words?, byAgent: Bool) {
        guard isDrawn else { return }
        opened = false
        if let step {
            (takeOver, close) = (step.takeOver, step.close)
            say(words.follow(step.text, at: clock, byAgent: byAgent))
        }
        look = wanted
    }
    func open() {
        guard isDrawn, look == .face else { return }
        (opened, look) = (true, .full)
    }
    func hover(_ on: Bool) {
        hovered = on
        if up { hideLater() }
    }
    func pressClose() {
        guard isDrawn, look == .full, let close else { return }
        self.close = nil
        close()
        dismiss()
    }
    func takeOverIfUp() -> Bool {
        guard isDrawn, let run = takeOver else { return false }
        takeOver = nil
        onGone?(true)
        CraLog.note("mcp pill: Take Over")
        run()
        // It stays a moment longer, for the press to be seen; another agent's step meanwhile keeps it up.
        after(0.12) { if $0.takeOver == nil { $0.dismiss() } }
        return true
    }
    func dismiss(tookOver: Bool = false) {
        hides += 1
        waits += 1
        let was = up
        (takeOver, close, session, opened, hovered, words, up, parked) = (nil, nil, nil, false, false, .init(), false, false)
        if was { onGone?(tookOver) }
    }

    private func hideLater() {
        hides += 1
        guard !hovered else { return }
        let mine = hides
        after(lingers) { if $0.hides == mine { $0.dismiss() } }
    }
    /// Holds it: a pill let go of by its window still goes.
    private func after(_ time: TimeInterval, _ then: @escaping @MainActor (AgentPill) -> Void) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(time))
            then(self)
        }
    }
}

/// A window's pills, its glow and its agents' cursors (MainWindowController+AgentPills.swift).
@MainActor
@Observable
final class AgentPills {
    /// A step's words, and the Take Over and × of its agent.
    struct Words { let text: String; let takeOver: () -> Void; let close: () -> Void }

    @ObservationIgnored unowned let shell: Shell
    let one = AgentPill()
    private(set) var each: [UUID: AgentPill] = [:]
    private(set) var order: [UUID] = []
    private(set) var cursors: [UUID: AgentsState.Cursor] = [:]
    private(set) var glowSteps = 0
    @ObservationIgnored var tabs = MCPAgentPresence.PillTabs<Words>()
    @ObservationIgnored private var shown: [UUID]?
    private var glowTab: UUID?
    @ObservationIgnored private var cursorTurns = 0
    @ObservationIgnored private var cursorHides: [UUID: Int] = [:]

    init(_ shell: Shell) { self.shell = shell }

    private var server: MCPServer { .shared }
    private var visible: [UUID] { shell.agents.visibleTabIDs }

    /// The person can see the tab's page: it is in this window, which is on screen.
    func isWatched(_ tab: UUID) -> Bool {
        visible.contains(tab) && shell.shared.holders[tab] ?? shell.window == shell.window && shell.library.page == nil && shell.settingsPage == nil
    }
    private var watched: Set<UUID> { Set(visible.filter(isWatched)) }

    func step(_ text: String, tab: UUID?, session: UUID, lingers: TimeInterval, takeOver: @escaping () -> Void, close: @escaping () -> Void) {
        if one.shownLook == nil { tabs = .init() }
        shown = visible
        let step = MCPAgentPresence.PillTabs<Words>.Step(session: session, tab: tab, at: Date(), words: .init(text: text, takeOver: takeOver, close: close))
        if let look = tabs.step(step, watched: watched, linger: lingers) {
            one.show(text, tabWatched: look == .full, lingers: lingers, takeOver: takeOver, close: close)
        } else { one.stay(lingers: lingers) }
        glowTab = tab
        glowSteps += 1
    }
    func step(_ text: String, own tab: UUID?, session: UUID?, lingers: TimeInterval, takeOver: @escaping () -> Void, close: @escaping () -> Void) {
        glowTab = tab
        glowSteps += 1
        guard let tab else { return }
        let pill = pill(for: tab)
        pill.session = session
        pill.show(text, drawn: isWatched(tab), lingers: lingers, takeOver: takeOver, close: close)
    }
    private func pill(for tab: UUID) -> AgentPill {
        if let pill = each[tab] { return pill }
        let pill = AgentPill()
        pill.onGone = { [weak self, weak pill] _ in
            // One taken over says so again as it goes, by when the tab may have another agent's.
            guard let self, let pill, self.each[tab] === pill else { return }
            self.each[tab] = nil
            self.order.removeAll { $0 == tab }
        }
        each[tab] = pill
        order.append(tab)
        return pill
    }

    /// Before each telling: the pills follow the tabs in front at once, not at the agent's next step.
    func settle() {
        if server.pillPerPage {
            for (tab, pill) in each {
                if shell.store.item(tab) == nil, !server.isWindowless(tab) { pill.dismiss(tookOver: true) }
                else if !isWatched(tab) { pill.away() }
                else if pill.parked { pill.back() }
            }
        } else if let before = shown, one.shownLook != nil,
                  let follow = tabs.follow(shown: visible, before: before, watched: watched, at: Date(), linger: server.linger.seconds) {
            let byAgent = shell.agents.agentMovesTheFront
            shown = visible
            one.follow(follow.look, step: follow.newStep?.words, byAgent: byAgent)
        }
        shell.agents.agentMovesTheFront = false
        for tab in cursors.keys where !isWatched(tab) { hideCursor(tab) }
    }

    /// Ctrl+.: the agent instead of the page.
    func takeOver() -> Bool {
        guard server.pillPerPage else { return one.takeOverIfUp() || server.takeOverClosedPill(in: shell.window) }
        guard let tab = shell.store.selectedTabID(window: shell.window) else { return false }
        if MCPAgentPresence.takeOverTab(focused: tab, drawn: order.filter { each[$0]?.isDrawn == true }) != nil, each[tab]?.takeOverIfUp() == true { return true }
        return server.takeOverClosedPill(tab: tab)
    }
    func pill(over page: UUID?) -> AgentPill? { page.map { each[$0] } ?? one }

    func dropAll() {
        for pill in each.values { pill.dismiss() }
        (each, order) = ([:], [])
        one.dismiss()
        (tabs, shown, glowTab) = (.init(), nil, nil)
    }

    // MARK: The cursor

    func moveCursor(_ tab: UUID, to point: CGPoint, ms: Double) {
        guard isWatched(tab) else { return hideCursor(tab) }
        let zoom = Double(shell.shared.agentZoom[tab] ?? 1)
        var cursor: AgentsState.Cursor
        if let last = cursors[tab] {
            cursor = last
            cursor.ms = max(ms * 1000, 16)
            let (dx, dy) = (Double(point.x) - last.x, Double(point.y) - last.y)
            if hypot(dx, dy) > 1 { cursor.look = look(dx, dy) }
        } else {
            cursorTurns += 1
            cursor = .init(page: tab, x: 0, y: 0, zoom: zoom, ms: 0, look: [0, 0], turn: cursorTurns)
        }
        (cursor.x, cursor.y, cursor.zoom) = (Double(point.x), Double(point.y), zoom)
        cursors[tab] = cursor
        keepCursor(tab)
    }
    /// As far as MCPAgentPresence.gaze says, of a reach of 1.
    private func look(_ dx: Double, _ dy: Double) -> [Double] {
        let v = MCPAgentPresence.gaze(dx: dx, dy: dy, reach: 1)
        return [Double(v.dx), Double(v.dy)]
    }
    func pressCursor(_ tab: UUID) {
        guard cursors[tab] != nil else { return }
        cursors[tab]?.presses += 1
        keepCursor(tab)
    }
    func scrollCursor(_ tab: UUID, at point: CGPoint, toward way: CGVector) {
        moveCursor(tab, to: point, ms: 0)
        guard cursors[tab] != nil else { return }
        cursors[tab]?.look = look(Double(way.dx), Double(way.dy))
        cursors[tab]?.scrolls += 1
    }
    func hideCursor(_ tab: UUID) { if cursors[tab] != nil { cursors[tab] = nil } }
    private func keepCursor(_ tab: UUID) {
        cursorHides[tab, default: 0] += 1
        let mine = cursorHides[tab]
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(MCPServer.shared.linger.seconds))
            if let self, self.cursorHides[tab] == mine { self.hideCursor(tab) }
        }
    }

    // MARK: Going

    func dismiss(session: UUID?, windowPill: Bool, perPageSession: Bool, perPageTabs: Set<UUID>, cursorTabs: Set<UUID>, windowTabs: Set<UUID>, all: Bool) {
        if all {
            dropAll()
            cursors = [:]
            return
        }
        if let session {
            let matches = tabs.shown?.session == session
            tabs.clear(session: session)
            if matches {
                if windowPill { one.dismiss(tookOver: true) }
                if let tab = glowTab, cursorTabs.contains(tab) || !shell.agents.sidebarUI.agentTabIDs.contains(tab) { glowTab = nil }
            }
            if perPageSession { for pill in each.values where pill.session == session { pill.dismiss(tookOver: true) } }
        }
        if !windowTabs.isEmpty {
            let had = tabs.shown != nil
            tabs.removeTabs(windowTabs)
            if had, tabs.shown == nil { one.dismiss(tookOver: true) }
        }
        for tab in perPageTabs { each[tab]?.dismiss(tookOver: true) }
        for tab in cursorTabs {
            hideCursor(tab)
            if glowTab == tab { glowTab = nil }
        }
    }

    // MARK: Told

    private var glowing: UUID? {
        func shows(_ tab: UUID) -> Bool {
            MCPAgentPresence.PageGlow.shows(enabled: server.pageGlow, pillUp: server.pillPerPage ? each[tab]?.isUp == true : one.isUp, tabWatched: isWatched(tab))
        }
        guard server.pillPerPage else {
            return MCPAgentPresence.PageGlow.tab(stepped: glowTab, shown: visible, working: shell.agents.sidebarUI.agentTabIDs).flatMap { shows($0) ? $0 : nil }
        }
        let drawn = order.filter(shows)
        return shell.store.selectedTabID(window: shell.window).flatMap { drawn.contains($0) ? $0 : nil } ?? drawn.first
    }

    var state: AgentsState? {
        let ui = shell.agents.sidebarUI
        var state = AgentsState()
        if server.pillPerPage {
            state.pills = order.compactMap { tab in each[tab].flatMap { $0.isDrawn ? .init(page: tab, text: $0.text, face: false) : nil } }
        } else if one.isDrawn { state.pills = [.init(text: one.text, face: one.look == .face)] }
        state.cursors = cursors.values.sorted { $0.page.uuidString < $1.page.uuidString }
        state.glow = glowing.map { .init(page: $0, steps: glowSteps) }
        state.faces = ui.agentTabIDs.sorted { $0.uuidString < $1.uuidString }
        if !state.faces.isEmpty {
            state.mark = [.glow, .tint].contains(server.sidebarMark) ? server.sidebarMark.rawValue : nil
            if server.sidebarMark == .spaceFace {
                let store = shell.store, tabs = Dictionary(grouping: ui.agentTabIDs) { store.spaceID(ofItem: $0) }
                state.spaces = store.pagedSpaces(window: shell.window).compactMap { space in
                    tabs[space.id].map { .init(id: space.id, tip: MCPAgentPresence.spaceFaceTip(agents: $0.compactMap { ui.agentNames[$0] }, tabs: $0.count, space: space.title)) }
                }
            }
        }
        let stack = MCPAgentPresence.cardStack(media: [], agents: ui.agentCards, onScreen: Set(visible), enabled: server.agentCard, alwaysShow: server.waitingHandoffTabs)
        state.cards = stack.compactMap { item in
            guard case .agent(let tab) = item, let card = ui.agentCards.first(where: { $0.tab == tab }) else { return nil }
            let click = switch MCPAgentPresence.cardClick(windowless: server.isWindowless(tab), waitingHandoff: server.isWaitingHandoff(tab)) {
            case .openPage: "open"
            case .openHandoffWindow: "handoff"
            case .offerTakeOver: "takeOver"
            }
            return .init(tab: tab, text: card.text, click: click)
        }
        return state == AgentsState() ? nil : state
    }
}

extension MainWindowController {
    /// The server only asks whether it is up.
    var windowAgentPill: AgentPill { pills.one }
    func showWindowAgentPill(_ text: String, tab: UUID?, session: UUID, lingers: TimeInterval, takeOver: @escaping () -> Void, close: @escaping () -> Void) {
        pills.step(text, tab: tab, session: session, lingers: lingers, takeOver: takeOver, close: close)
    }
    func showAgentPill(_ text: String, tab: UUID?, session: UUID? = nil, lingers: TimeInterval, takeOver: @escaping () -> Void, close: @escaping () -> Void) {
        pills.step(text, own: tab, session: session, lingers: lingers, takeOver: takeOver, close: close)
    }
    func dropAgentPills() { pills.dropAll() }
    func dismissAgentPresence(session: UUID? = nil, dismissWindowPillIfSessionMatches: Bool = false, dismissPerPageForSession: Bool = false, dismissPerPageTabs: Set<UUID> = [],
                              hideCursorTabs: Set<UUID> = [], removeWindowPillTabs: Set<UUID> = [], dismissAllPills: Bool = false) {
        pills.dismiss(session: session, windowPill: dismissWindowPillIfSessionMatches, perPageSession: dismissPerPageForSession, perPageTabs: dismissPerPageTabs,
                      cursorTabs: hideCursorTabs, windowTabs: removeWindowPillTabs, all: dismissAllPills)
    }
    func agentPointer(for id: UUID) -> MCPPointerWatcher? { runtime(for: id) == nil ? nil : AgentPointer(pills, id) }
}

/// MCPInput's pointer in one tab.
@MainActor
final class AgentPointer: MCPPointerWatcher {
    private let pills: AgentPills, tab: UUID
    init(_ pills: AgentPills, _ tab: UUID) { (self.pills, self.tab) = (pills, tab) }
    var isWatched: Bool { pills.isWatched(tab) }
    func moved(to point: CGPoint, duration: Double) { pills.moveCursor(tab, to: point, ms: duration) }
    func pressed() { pills.pressCursor(tab) }
    func scrolls(at point: CGPoint, toward direction: CGVector) { pills.scrollCursor(tab, at: point, toward: direction) }
}
#endif
