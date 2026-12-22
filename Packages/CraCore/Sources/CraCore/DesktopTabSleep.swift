import Foundation

/// Tabs put to sleep on Windows and Linux, as BrowserManager does on the Mac (sleepIdleTabs, freezeIdleTabs,
/// closeSleptPages): which pages TabSleepPolicy asks, what their answers mean, and what is known of each meanwhile.
public struct DesktopTabSleep: Sendable {
    /// What else is known of a page now.
    public struct Facts: Equatable, Sendable {
        public var loading, pictureInPicture, capturing, audible: Bool
        public init(loading: Bool = false, pictureInPicture: Bool = false, capturing: Bool = false, audible: Bool = false) {
            (self.loading, self.pictureInPicture, self.capturing, self.audible) = (loading, pictureInPicture, capturing, audible)
        }
    }

    /// What the engine says of a page asked: what each script gave (nothing when it failed), Chromium's own reasons not to
    /// freeze it, and whether DevTools are on it.
    public struct Answer: Equatable, Sendable {
        public var typed: String?
        public var beforeUnload: String?
        public var reasons: [String]
        public var devTools: Bool
        public init(typed: String?, beforeUnload: String?, reasons: [String] = [], devTools: Bool = false) {
            (self.typed, self.beforeUnload, self.reasons, self.devTools) = (typed, beforeUnload, reasons, devTools)
        }
    }

    private struct Page: Sendable {
        var url: String
        var hiddenAt: Date?
        var audibleAt: Date?
        var asleep = false
        var askAfter: Date?
        var votes = false
        /// Asked, and out of sight since before this.
        var asked: Date?
    }

    /// Asked again after this once it refused (BrowserManager.refusalBackoff).
    public static let refusalBackoff: TimeInterval = 10 * 60
    /// AppComposition.tabFreezeAfter.
    public static let freezeAfter: TimeInterval = 30 * 60

    private var pages: [UUID: Page] = [:]
    private var visible: Set<UUID> = []
    private var lastPass: Date?
    private var lastSweep: (at: Date, level: PerfSystemSample.Pressure)?

    public init() {}

    public func isAsleep(_ id: UUID) -> Bool { pages[id]?.asleep == true }

    // MARK: What happens to pages

    /// A page is there, at `url`: new, or gone elsewhere.
    public mutating func loaded(_ id: UUID, url: String, now: Date) {
        if pages[id] == nil { pages[id] = Page(url: url, hiddenAt: visible.contains(id) ? nil : now) }
        pages[id]?.url = url
        pages[id]?.asked = nil
        pages[id]?.asleep = false
    }

    public mutating func gone(_ id: UUID) { pages[id] = nil }

    /// It started or stopped playing sound.
    public mutating func heard(_ id: UUID, now: Date) { pages[id]?.audibleAt = now }

    /// An agent works in the page: the time out of sight starts again (BrowserManager.touchedByAgent). True: it slept, to wake.
    public mutating func touched(_ id: UUID, now: Date) -> Bool {
        guard let page = pages[id] else { return false }
        if page.hiddenAt != nil { pages[id]?.hiddenAt = now }
        pages[id]?.asked = nil
        pages[id]?.asleep = false
        return page.asleep
    }

    /// The tabs the windows show now. Gives the sleeping ones among them, to wake.
    public mutating func shows(_ tabs: Set<UUID>, now: Date) -> [UUID] {
        guard tabs != visible else { return [] }
        for id in visible.subtracting(tabs) { pages[id]?.hiddenAt = now }
        visible = tabs
        return tabs.sorted { $0.uuidString < $1.uuidString }.filter { id in
            guard let page = pages[id] else { return false }
            pages[id]?.hiddenAt = nil
            pages[id]?.asked = nil
            pages[id]?.asleep = false
            return page.asleep
        }
    }

    // MARK: Passes

    /// Whether the minute's pass runs, and that it does.
    public mutating func passes(now: Date) -> Bool {
        guard TabSleepPolicy.passDue(lastPass: lastPass, now: now) else { return false }
        lastPass = now
        return true
    }

    /// The sweep a shortage of memory calls for, if any.
    public mutating func sweep(_ pressure: PerfSystemSample.Pressure, _ settings: AppSettings, now: Date) -> TabSleepPolicy? {
        guard TabSleepPolicy.sweepsForPressure(pressure, enabled: settings.tabsSleep(under: pressure), lastSweep: lastSweep?.at, lastLevel: lastSweep?.level, now: now)
        else { return nil }
        lastSweep = (now, pressure)
        return .memoryPressure(pressure)
    }

    /// The pages of `window` that `policy` asks now: the engine puts its questions to each, and `answered` has what came back.
    public mutating func asks(_ policy: TabSleepPolicy, in window: Set<UUID>, now: Date, keepsActive: (String) -> Bool, facts: (UUID) -> Facts) -> [UUID] {
        let cutoff = now.addingTimeInterval(-policy.hiddenFor)
        var asked: [UUID] = []
        for id in policy.candidates(known(window, keepsActive), visible: visible.intersection(window).sorted { $0.uuidString < $1.uuidString }, now: now) {
            guard let page = pages[id], hold(id, page, facts(id), before: cutoff) == nil, page.askAfter.map({ $0 <= now }) ?? true else { continue }
            if let limit = policy.limit, asked.count >= limit { break }
            pages[id]?.asked = cutoff
            asked.append(id)
        }
        return asked
    }

    /// Whether the page asked goes to sleep. One that may not is left alone for a while.
    public mutating func answered(_ id: UUID, _ answer: Answer, now: Date, facts: Facts) -> Bool {
        guard let page = pages[id], let cutoff = page.asked else { return false }
        pages[id]?.asked = nil
        guard hold(id, page, facts, before: cutoff) == nil, !answer.devTools else { return false }
        let refusals = [answer.typed ?? "no reply", answer.beforeUnload ?? "no reply", TabSleepPolicy.refusal(freezingReasons: answer.reasons)]
        guard refusals.allSatisfy(\.isEmpty) else {
            pages[id]?.askAfter = now.addingTimeInterval(Self.refusalBackoff)
            return false
        }
        return true
    }

    /// Its page went to sleep, or Chromium kept it: it was about to go elsewhere. True: it sleeps, out of sight.
    public mutating func slept(_ id: UUID, _ on: Bool, now: Date) -> Bool {
        guard pages[id] != nil else { return false }
        guard on, !visible.contains(id) else {
            if !on { pages[id]?.askAfter = now.addingTimeInterval(Self.refusalBackoff) }
            return false
        }
        pages[id]?.asleep = true
        pages[id]?.votes = false
        return true
    }

    /// The pages of `window` whose vote for being frozen changes: out of sight for half an hour, not one of the ten used
    /// last nor in the player nor kept active.
    public mutating func votes(in window: Set<UUID>, now: Date, after: TimeInterval = freezeAfter, player: Set<UUID>, keepsActive: (String) -> Bool) -> [(id: UUID, on: Bool)] {
        let known = known(window, keepsActive), cutoff = now.addingTimeInterval(-after)
        let recent = TabSleepPolicy.recentlyShown(known, visible: visible.intersection(window).sorted { $0.uuidString < $1.uuidString }, count: TabSleepPolicy.protectedRecentTabs)
        return known.sorted { $0.id.uuidString < $1.id.uuidString }.compactMap { page in
            let on = !recent.contains(page.id) && page.hiddenAt.map { $0 < cutoff } == true && !player.contains(page.id) && !page.keptActive
            guard on != pages[page.id]?.votes else { return nil }
            pages[page.id]?.votes = on
            return (page.id, on)
        }
    }

    /// The sleeping pages of `window` past what a window keeps, to close (RetainedPageBudget, #616).
    public func closes(in window: Set<UUID>, budget: Int = RetainedPageBudget.perWindow, facts: (UUID) -> Facts) -> [UUID] {
        RetainedPageBudget.unloads(pages.filter { window.contains($0.key) }.map { id, page in
            .init(id: id, discarded: page.asleep, hiddenAt: page.hiddenAt, visible: visible.contains(id), busy: facts(id) != Facts())
        }, budget: budget)
    }

    // A sleeping page holds none of the ten places.
    private func known(_ window: Set<UUID>, _ keepsActive: (String) -> Bool) -> [TabSleepPolicy.Page] {
        pages.filter { window.contains($0.key) && !$0.value.asleep }.map { .init(id: $0, hiddenAt: $1.hiddenAt, audibleAt: $1.audibleAt, keptActive: keepsActive($1.url)) }
    }

    private func hold(_ id: UUID, _ page: Page, _ facts: Facts, before cutoff: Date) -> TabSleepPolicy.Hold? {
        TabSleepPolicy.hold(.init(discarded: page.asleep, hiddenAt: page.hiddenAt, audibleAt: page.audibleAt, visible: visible.contains(id), loading: facts.loading,
                                  pictureInPicture: facts.pictureInPicture, capturing: facts.capturing, audible: facts.audible), before: cutoff)
    }
}
