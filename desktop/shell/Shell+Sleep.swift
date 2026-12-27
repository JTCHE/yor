import CraCore
import CraEngine
import Foundation

/// Tabs put to sleep to save memory (BrowserManager.sleepIdleTabs, AppDelegate's minute): DesktopTabSleep says which, the engine
/// asks each page what it would lose and lets it go.
extension Shared {
    /// A test's days go by faster: CRA_SLEEP_SPEED seconds each second.
    private static let speed = max(1, ProcessInfo.processInfo.environment["CRA_SLEEP_SPEED"].flatMap(Double.init) ?? 1)
    private static let started = Date()
    var sleepNow: Date {
        let now = Date()
        return Self.speed == 1 ? now : Self.started.addingTimeInterval(now.timeIntervalSince(Self.started) * Self.speed)
    }

    func startSleep() {
        PageProbes.tell()
        sleepTurns()
        watch({ $0.store.settings.keepActiveSites }, last: store.settings.keepActiveSites) { [weak self] _ in self?.tellEngine("keepActive") }
    }

    private func sleepTurns() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(max(0.2, TabSleepPolicy.passInterval / Self.speed)))
            guard let self, Shared.running === self else { return }
            sleepPass()
            sleepTurns()
        }
    }

    private func sleepPass() {
        guard sleep.passes(now: sleepNow) else { return }
        vote()
        for ids in heldPages().values {
            if store.settings.tabSleepTimerEnabled { sleep(.timer(store.settings.tabSleepAfter), in: ids) }
            // Their history comes back with them, as an unloaded page's.
            for id in sleep.closes(in: ids, facts: facts) { closeAsleep(id) }
        }
        sweep()
        tellEngine("keepActive")
    }

    /// From the engine: the computer runs short of memory, or no longer.
    func memory(_ command: ShellCommand) -> Bool {
        guard let level = command.title.flatMap(PerfSystemSample.Pressure.init) else { return false }
        pressure = level
        guard level.isShort else { return true }
        tellEngine("reclaimMemory")
        vote()
        sweep()
        return true
    }

    /// The tabs' pages, by the window that has them.
    private func heldPages() -> [UUID: Set<UUID>] {
        Dictionary(grouping: pages.keys.filter { store.item($0)?.isTab == true }) { holders[$0] ?? store.lastNormalWindowID }.mapValues(Set.init)
    }

    private func facts(_ id: UUID) -> DesktopTabSleep.Facts {
        .init(loading: pageNavs[id]?.loading == true, pictureInPicture: pictures.inside == id, capturing: capturing.contains(id), audible: audible.contains(id))
    }

    private func vote() {
        let settings = store.settings, cards = Set(player.entries.map(\.id))
        for ids in heldPages().values {
            for vote in sleep.votes(in: ids, now: sleepNow, player: cards, keepsActive: settings.keepsActive) { tellEngine("freezeVote", id: vote.id, n: vote.on ? 1 : 0) }
        }
    }

    private func sweep() {
        guard let policy = sleep.sweep(pressure, store.settings, now: sleepNow) else { return }
        for ids in heldPages().values { sleep(policy, in: ids) }
    }

    private func sleep(_ policy: TabSleepPolicy, in ids: Set<UUID>) {
        for id in sleep.asks(policy, in: ids, now: sleepNow, keepsActive: store.settings.keepsActive, facts: facts) {
            tellEngine("sleepAsk", id: id, text: PageProbes.typed, title: awaits { [weak self] text in
                guard let self, let told = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any] else { return }
                let answer = DesktopTabSleep.Answer(typed: told["typed"] as? String, beforeUnload: told["beforeUnload"] as? String,
                                                    reasons: told["reasons"] as? [String] ?? [], devTools: told["devTools"] as? Bool == true)
                guard sleep.answered(id, answer, now: sleepNow, facts: facts(id)) else { return }
                tellEngine("sleepPage", id: id, title: awaits { [weak self] in self?.slept(id, $0 == "true") })
            })
        }
    }

    private func slept(_ id: UUID, _ on: Bool) {
        guard sleep.slept(id, on, now: sleepNow) else {
            // Shown while it fell asleep.
            if on { tellEngine("wakePage", id: id) }
            return
        }
        (sounds[id], quiets[id]) = (nil, nil)
        if audible.contains(id) { audible.remove(id) }
        // The card would play nothing (#275).
        if player.entry(id) != nil { player.remove(id) }
        tellEngine("freezeVote", id: id, n: 0)
        reclaimSoon()
    }

    /// What a pass past a window's budget closes for good (RetainedPageBudget).
    private func closeAsleep(_ id: UUID) {
        guard let window = holders[id].flatMap({ windows[$0] }) ?? current else { return }
        order("unload", id: id, in: window.window)
        reclaimSoon()
    }

    /// Chromium's own process gives back what closed pages left it with, once closing has settled (MemoryReclaim).
    func reclaimSoon() {
        reclaims += 1
        let turn = reclaims
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(MemoryReclaim.settle))
            if let self, reclaims == turn { tellEngine("reclaimMemory") }
        }
    }

    /// From the engine: the sites Chrome keeps active in the profile `profile` (ChromeKeepActiveSites.apply). An edit on its own
    /// page joins Cra's list, and Cra's list is written there.
    func keepsActive(_ command: ShellCommand) -> Bool {
        guard let folder = command.profile, let now = command.text.flatMap({ (try? JSONSerialization.jsonObject(with: Data($0.utf8))) as? [String: Any] }) else { return false }
        let sites = Set(now.keys)
        if let last = keptActive[folder], last != sites { store.settings.adoptChromeEdits(current: sites, lastWritten: last) }
        guard let wanted = store.settings.chromeDiscardExceptions(current: now, now: Date()) else {
            keptActive[folder] = sites
            return true
        }
        guard let data = try? JSONSerialization.data(withJSONObject: wanted, options: .sortedKeys) else { return false }
        keptActive[folder] = Set(wanted.keys)
        tellEngine("keepActive", text: String(decoding: data, as: UTF8.self), profile: folder)
        return true
    }
}

extension Shell {
    var keepActiveState: DesktopKeepActive? {
        guard let list = showsKeepActive, settingsPage == (list == .active ? .environment : .pages) else { return nil }
        return .init(store.settings, list: list, addresses: store.allTabs().filter { !store.isIncognito(item: $0.id) && !store.isLocked(item: $0.id) }.compactMap { $0.tab?.url })
    }

    /// `title`: "add" the site `url`, or a new one to type; to the site `id`: "host" (`url`), "subdomains" (`on`), "remove"; "close".
    func run(keepActive command: ShellCommand) -> Bool {
        guard let list = showsKeepActive else { return false }
        let act: DesktopKeepActive.Act
        switch (command.title, command.id) {
        case ("add", _): act = .add(command.url ?? "")
        case ("host", let id?): act = .host(id, command.url ?? "")
        case ("subdomains", let id?): act = .subdomains(id, command.on == true)
        case ("remove", let id?): act = .remove(id)
        case ("close", _):
            closeKeepActive()
            return true
        default: return false
        }
        return DesktopKeepActive.act(act, on: list, in: &store.settings)
    }

    func closeKeepActive() {
        guard let list = showsKeepActive else { return }
        showsKeepActive = nil
        _ = DesktopKeepActive.act(.close, on: list, in: &store.settings)
    }
}

/// What Cra's own world has in every page (PageScript.isolatedWorld): the fields the user typed in, and the tab's volume.
enum PageProbes {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var shield = ""

    static let recorder = """
    (() => {
      if (window.__cra) return;
      const typedByEl = new WeakMap();
      const cra = window.__cra = { typed: new Set(), volume: 1 };
      addEventListener('play', e => { if (cra.volume < 1 && e.target instanceof HTMLMediaElement) e.target.volume = cra.volume; }, true);
      const onInput = e => {
        const t = e.isTrusted && e.composedPath()[0];
        if (!(t instanceof Element)) return;
        const existing = typedByEl.get(t);
        if (existing) {
          existing.href = location.href;
          cra.typed.add(existing);
          return;
        }
        const entry = { ref: new WeakRef(t), href: location.href };
        typedByEl.set(t, entry);
        cra.typed.add(entry);
        if (cra.typed.size > 16) {
          for (const item of cra.typed) if (!item.ref.deref()) cra.typed.delete(item);
        }
      };
      let inputArmed = false;
      const armEvents = ['keydown', 'pointerdown', 'beforeinput'];
      const armInput = e => {
        if (inputArmed || !e.isTrusted) return;
        inputArmed = true;
        for (const name of armEvents) removeEventListener(name, armInput, true);
        addEventListener('input', onInput, true);
      };
      for (const name of armEvents) addEventListener(name, armInput, true);
    })();
    """

    /// "typed" while text the user typed is still there on the same address (BrowserManager.sleepProbe).
    static let typed = """
    (() => {
      const edited = e => e.isContentEditable ? e.textContent.trim() !== ''
        : e.type === 'checkbox' || e.type === 'radio' ? e.checked !== e.defaultChecked
        : e.tagName === 'SELECT' ? [...e.options].some(o => o.selected !== o.defaultSelected)
        : (e.value ?? '') !== '';
      for (const entry of window.__cra?.typed ?? []) {
        const e = entry.ref.deref();
        if (!e || entry.href !== location.href) { window.__cra.typed.delete(entry); continue; }
        if (!e.isConnected) continue;
        if (edited(e)) return 'typed';
      }
      return '';
    })()
    """

    static func volume(_ v: Double) -> String {
        "(v => { if (window.__cra) window.__cra.volume = v; document.querySelectorAll('video,audio').forEach(m => m.volume = v); })(\(v))"
    }

    /// `op`: "play" plays the element that played last, or the first; "pause" pauses them all.
    static func elements(_ op: String) -> String {
        """
        (op => {
          const media = [...document.querySelectorAll('video,audio')];
          if (op === 'pause') media.forEach(m => m.pause());
          else (media.find(m => m.currentTime > 0 && !m.ended) ?? media[0])?.play();
          return op === 'pause' ? 'paused' : 'playing';
        })('\(op)')
        """
    }

    /// The subtitles of a video in Picture in Picture; another word for each run.
    private static let captions = DesktopPictureCaptions.source(channel: "cra" + UUID().uuidString.replacingOccurrences(of: "-", with: ""))

    /// The engine has one script for that world: these and the ad blocking's, when it has one.
    static func tell(shield new: String? = nil) {
        lock.lock()
        defer { lock.unlock() }
        if let new { shield = new }
        CraEngineRuntime.orders?("quietScript", [recorder, captions, shield].joined(separator: "\n"), nil, nil)
    }
}
