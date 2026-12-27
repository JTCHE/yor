import CraCore
import Foundation

// Notify Me (PageWatchLive.swift, NotifyMePopover.swift, NotifyMeWatchList.swift): pages read now and then with no window, judged
// on this computer by PageWatchWords, which stands for the Mac's Apple Intelligence.

/// The popover over the page: what to look for, and how often.
struct NotifyMeState: Encodable {
    struct Often: Encodable { var id: PageWatchInterval; var title: String }
    var page: String
    var lookFor: String
    var interval: PageWatchInterval
    var often = PageWatchInterval.allCases.map { Often(id: $0, title: $0.title) }
    /// The page is watched already: it can stop.
    var watched: Bool
    var problem: String?
}

/// Settings ▸ Notify Me ▸ Pages….
struct WatchesState: Encodable {
    struct Row: Encodable { var id: UUID; var name: String; var lookFor: String; var interval: PageWatchInterval; var what: String; var status: String; var checking: Bool? }
    var rows: [Row]
    var often = PageWatchInterval.allCases.map { NotifyMeState.Often(id: $0, title: $0.title) }
}

/// The popover's page, and what its last try said.
struct NotifyMe: Equatable { var tab: UUID; var problem: String? }

extension PageWatchService {
    static let shared = PageWatchService(
        clock: LiveScheduler.shared,
        load: { url, folder in await Shared.running?.read(watched: url, folder: folder) },
        model: PageWatchWords.calls,
        notify: { PageWatchNotifier.shared.deliver($0, answer: $1) },
        tellBroken: { PageWatchNotifier.shared.tellBroken($0, content: $1) },
        modelAvailable: { true },
        enabled: { Shared.running?.store.settings.notifyMe == true },
        // The stand-in for the Mac's path is the folder itself.
        profilePath: { id in Shared.running?.store.profile(id)?.directoryName })
}

/// The engine shows them (watched_pages.cc); each system has its own switch for them.
@MainActor
private final class EngineNotifications: PageWatchNotificationCenter {
    func permission() async -> PageWatchNotificationPermission { .allowed }
    func requestPermission() async -> PageWatchNotificationPermission { .allowed }
    func post(identifier: String, title: String, body: String, userInfo: [String: String]) {
        guard let shared = Shared.running, let data = try? shared.encoder.encode(["id": identifier, "title": title, "body": body]) else { return }
        shared.notified[identifier] = userInfo
        shared.tellEngine("notify", text: String(decoding: data, as: UTF8.self))
    }
}

extension PageWatchNotifier {
    static let shared = PageWatchNotifier(center: EngineNotifications()) { watch, _ in
        // The unread dot on its row; the system's own notification says the rest, over Cra too.
        if let shared = Shared.running, let tab = shared.tab(showing: watch) { shared.store.markUnread(tab) }
    }
}

extension Shared {
    func startNotifyMe() {
        // A locked space's page is told to nobody but its row.
        PageWatchNotifier.shared.isHidden = { [weak self] watch in self.flatMap { shared in shared.tab(showing: watch).map { shared.store.isLocked(item: $0) } } ?? false }
        store.notifyMeChanged = { $0 ? PageWatchService.shared.tick() : PageWatchService.shared.cancelAll() }
        PageWatchService.shared.start()
    }

    /// `url` read in the profile's folder, or nil when it didn't load or has no text. A check given up answers nil at once.
    fileprivate func read(watched url: String, folder: String?) async -> PageWatchContent.Page? {
        struct Stopped: Decodable { var stopped: String }
        guard let data = try? encoder.encode(["url": url, "script": PageWatchContent.script]) else { return nil }
        let said = await withCheckedContinuation { (answer: CheckedContinuation<String, Never>) in
            tellEngine("readPage", text: String(decoding: data, as: UTF8.self), title: awaits { answer.resume(returning: $0) }, profile: folder)
        }
        if let stopped = try? JSONDecoder().decode(Stopped.self, from: Data(said.utf8)) { return .init(url: stopped.stopped, title: "", text: "") }
        return PageWatchContent.page(said)
    }

    /// The sidebar tab on `watch`'s page in its profile, outside incognito windows.
    fileprivate func tab(showing watch: PageWatch) -> UUID? {
        let profile = store.profile(watch.profileID)?.id
        return store.allTabs().first { item in
            guard let url = item.tab?.url, watch.isPage(url), !store.isIncognito(item: item.id) else { return false }
            return store.profileID(item: item.id) == profile
        }?.id
    }

    /// AppDelegate.openWatchedPage: its tab, else a new one in a space of its profile.
    func openWatched(_ url: String, profileID: UUID?, from source: Shell) {
        let watch = PageWatch(url: url, title: "", profileID: profileID, createdAt: Date())
        if let tab = tab(showing: watch), let space = store.spaceID(ofItem: tab) {
            let window = browserWindow(for: space)
            store.activeWindowID = window
            store.selectTab(tab, in: space, window: window)
            return bring(window, from: source)
        }
        let profile = store.profile(profileID)
        let spaces = store.orderedSpaces.map { PageWatchOpening.Space(id: $0.id, profileID: store.profileID(space: $0.id), incognito: store.isIncognito(space: $0.id)) }
        let space = PageWatchOpening.space(profileID: profile?.id, front: store.focusedSpaceID(window: store.lastNormalWindowID), spaces: spaces) ?? {
            let made = store.createSpace(title: store.profileName(profile?.id), emoji: "", focus: false).id
            store.setProfile(profile?.id, forSpace: made)
            return made
        }()
        let window = browserWindow(for: space)
        store.activeWindowID = window
        store.createTab(url: url, in: space, select: true, window: window)
        bring(window, from: source)
    }
}

extension Shell {
    var notifyMeState: NotifyMeState? {
        guard let asked = notifyMe, let item = store.item(asked.tab), let tab = item.tab else { return nil }
        let watch = PageWatchService.shared.watch(url: tab.url, profileID: store.profileID(item: asked.tab))
        return .init(page: item.displayTitle.isEmpty ? URL(string: tab.url)?.host ?? "" : item.displayTitle, lookFor: watch?.lookFor ?? "", interval: watch?.interval ?? .daily,
                     watched: watch != nil, problem: asked.problem)
    }

    var watchesState: WatchesState? {
        guard settingsPage == .pages, showsWatches else { return nil }
        let service = PageWatchService.shared
        return .init(rows: service.watches.watches.map {
            .init(id: $0.id, name: PageWatchStatus.name($0), lookFor: $0.lookFor, interval: $0.interval, what: "\(PageWatchStatus.lookFor($0)) · \($0.interval.title)",
                  status: service.checkingID == $0.id ? L10n.tr("Checking…") : PageWatchStatus.line(for: $0, now: Date()), checking: service.checkingID == $0.id ? true : nil)
        })
    }

    func showNotifyMe(for id: UUID?) {
        guard let tab = id ?? store.selectedTabID, PageWatchService.shared.isOn, let url = store.item(tab)?.tab?.url else { return }
        if let refusal = PageWatchPolicy.refusal(url: url, incognito: store.isIncognito(item: tab)) { return toast(DesktopSync.words(refusal.message)) }
        if store.selectedTabID != tab { store.selectTab(tab, window: window) }
        notifyMe = .init(tab: tab)
    }

    /// `title`: "confirm" with the sentence `text` and the interval `url`, "stop" or "close"; and in the settings "checkNow", "save",
    /// "remove" the watch `id`, or "closeList". From the engine: may a watched page go to `url`; a notification `title` was clicked.
    func run(watch command: ShellCommand) -> Bool {
        let service = PageWatchService.shared
        if command.do == .mayRead { return PageWatchPolicy.canWatch(url: command.url ?? "", incognito: false) }
        if command.do == .notified {
            guard let target = command.title.flatMap({ shared.notified.removeValue(forKey: $0) }).flatMap(PageWatchNotifier.target) else { return false }
            shared.openWatched(target.url, profileID: target.profileID, from: self)
            return true
        }
        let interval = command.url.flatMap(PageWatchInterval.init)
        switch command.title {
        case "close": notifyMe = nil
        case "closeList": showsWatches = false
        case "confirm":
            guard let asked = notifyMe, let interval, let item = store.item(asked.tab), let tab = item.tab else { return false }
            let profile = store.profileID(item: asked.tab), lookFor = command.text ?? ""
            if let watch = service.watch(url: tab.url, profileID: profile) {
                service.edit(id: watch.id, lookFor: lookFor, interval: interval)
            } else if case .failure(let refusal) = service.add(url: tab.url, title: item.displayTitle, profileID: profile, lookFor: lookFor, interval: interval,
                                                                incognito: store.isIncognito(item: asked.tab)) {
                notifyMe?.problem = refusal.message
                return true
            }
            notifyMe = nil
            toast(L10n.tr("Cra will check this page ") + interval.title.lowercased())
        case "stop":
            guard let asked = notifyMe, let tab = store.item(asked.tab)?.tab, let watch = service.watch(url: tab.url, profileID: store.profileID(item: asked.tab)) else { return false }
            service.remove(id: watch.id)
            notifyMe = nil
            toast(L10n.tr("Cra stopped watching this page"))
        case "checkNow", "save", "remove":
            guard let id = command.id, service.watch(id: id) != nil else { return false }
            if command.title == "checkNow" { service.checkNow(id: id) }
            if command.title == "remove" { service.remove(id: id) }
            if command.title == "save" {
                guard let interval else { return false }
                service.edit(id: id, lookFor: command.text ?? "", interval: interval)
            }
        default: return false
        }
        return true
    }
}
