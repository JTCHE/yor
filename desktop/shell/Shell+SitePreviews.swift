import AppKit
import CraCore
import CraEngine
import Foundation

/// The card beside a favorite or a pinned tab (UI/Sidebar/FavoritePreviewCard.swift), and Live Calendar: what the Mac's own
/// services read (Services/LiveCalendarClient.swift, OutlookClient.swift), for the interface.
extension Shared {
    func startSitePreviews() {
        CGEventSource.asks = { Shared.running?.tellEngine("hiddenPage", title: "idle") }
        previewObservers = [LiveCalendarClient.changed, OutlookClient.changed, LiveFolderManager.checksChanged].map {
            NotificationCenter.default.addObserver(forName: $0, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Shared.running?.previewTurn += 1 } }
        }
        LiveCalendarClient.shared.favoriteKeys = { Set((Shared.running?.calendars(shown: false) ?? []).compactMap { c in CalendarPreview.embedURL(for: c.url).map { LiveCalendarClient.key($0, c.profile) } }) }
        LiveCalendarClient.shared.windowSeen = { Shared.running?.windows.values.contains { !$0.covered } ?? false }
        // Kept fresh as soon as a window shows one.
        watch({ $0.calendars(shown: true) }, last: []) { for c in $0 { LiveCalendarClient.shared.watch(favorite: c.url, profilePath: c.profile) } }
    }

    struct Calendar: Hashable {
        var url: String
        var profile: String?
    }

    /// The Calendar favorites: of the spaces on screen, or of all.
    func calendars(shown: Bool) -> Set<Calendar> {
        guard store.settings.liveCalendar else { return [] }
        let spaces = shown ? browsers.values.filter { !$0.incognito }.compactMap { store.space(store.focusedSpaceID(window: $0.window)) } : Array(store.spaces.values)
        var lists = Set<UUID>(), found = Set<Calendar>()
        for space in spaces where lists.insert(space.favoritesContainerID).inserted {
            for item in store.favoriteTabs(in: space) {
                if let url = item.tab?.url, CalendarPreview.isCalendar(url) { found.insert(Calendar(url: url, profile: store.profilePath(item: item.id))) }
            }
        }
        return found
    }

    /// The card an address has with these settings. Every row asks at every change: the addresses without one are kept.
    func previewCard(_ url: String) -> SidebarTabPreview? {
        if previewCards[url] == nil {
            if previewCards.count > 2000 { previewCards = [:] }
            previewCards[url] = SidebarTabPreview.card(for: url) != nil
        }
        return previewCards[url] == true ? SidebarTabPreview.kind(for: url, settings: store.settings) : nil
    }

    /// Gmail's unread mail. Signed out too, Arc says there is none.
    fileprivate func readMail(_ feed: String, profile: String?) {
        let key = feed + "|" + (profile ?? "")
        fetch(feed, headers: [:], profile: profile) { status, _, body in
            Task { @MainActor in
                guard let shared = Shared.running else { return }
                shared.inboxes[key] = (status == 200 ? GmailPreview.parse(body) : nil) ?? shared.inboxes[key] ?? .init(unread: 0, mails: [])
            }
        }
    }
}

extension Shell {
    // MARK: The card

    /// The address a row's card is about: a live folder's pull request has its own.
    private func previewed(_ item: SidebarItem) -> (url: String, pull: LiveFolderPluginItem?)? {
        guard item.isTab, let url = item.tab?.url else { return nil }
        let pull = item.tab?.liveItemURL == nil ? nil : LiveFolderManager.shared.pullRequestItem(for: item.id)
        return (pull?.url ?? url, pull)
    }

    /// SpaceColumnView.previewURL, SpaceListView.tabPreviewHover. The open tab has none: the interface knows it.
    func previewKind(_ item: SidebarItem) -> SidebarTabPreview? {
        guard !incognito, item.isTab, let at = previewed(item), let kind = shared.previewCard(at.url) else { return nil }
        if store.isFavorite(item.id) { return kind == .pullRequest ? nil : kind }
        return store.isPinned(item.id) && (kind != .pullRequest || at.pull != nil) ? kind : nil
    }

    var sitePreviewState: DesktopSitePreview? {
        guard let id = sitePreview, let item = store.item(id), id != store.selectedTabID(in: store.focusedSpaceID), let kind = previewKind(item), let at = previewed(item) else { return nil }
        _ = shared.previewTurn
        let now = Date(), beside = !store.isFavorite(id), profile = store.profilePath(item: id), url = at.url
        switch kind {
        case .gmail:
            guard let feed = GmailPreview.feedURL(for: url), let inbox = shared.inboxes[feed + "|" + (profile ?? "")] else { return nil }
            return .mails(id, beside: beside, inbox, compose: GmailPreview.composeURL(for: url), now: now)
        case .recentPages(let site):
            return .pages(id, beside: beside, site: site, RecentPagesPreview.pages(for: url, history: Array(store.history.values)), now: now)
        case .outlookMail:
            guard let state = OutlookClient.shared.state(for: url, profilePath: profile) else { return nil }
            if state.signedOut { return .signIn(id, beside: beside, text: L10n.tr("Sign in to your Email to see messages at a glance."), url: url) }
            return state.inbox.map { .mails(id, beside: beside, $0, compose: OutlookPreview.composeURL(for: url), now: now) }
        case .calendar, .notionCalendar, .outlookCalendar:
            let outlook = kind == .outlookCalendar, state: LiveCalendarClient.State?
            if outlook {
                state = OutlookClient.shared.state(for: url, profilePath: profile).map { .init(events: $0.events, signedOut: $0.signedOut, failed: $0.failed, fetched: $0.fetched) }
            } else {
                state = LiveCalendarClient.shared.state(for: kind == .notionCalendar ? NotionCalendarPreview.googleCalendar : url, profilePath: profile)
            }
            guard let state else { return nil }
            if state.signedOut {
                let service = outlook ? "Outlook" : "Google Calendar"
                return .signIn(id, beside: beside, text: L10n.tr("Sign in to \(service) to see today's meetings here."), url: url)
            }
            let new = kind == .notionCalendar ? NotionCalendarPreview.newEventURL : outlook ? OutlookPreview.newEventURL(for: url) : CalendarPreview.newEventURL(for: url)
            return .day(id, beside: beside, state.events, fetched: state.fetched, newEvent: new, turnOff: kind.turnOffTitle ?? "", opens: kind == .notionCalendar ? url : nil, now: now)
        case .pullRequest:
            guard let pull = at.pull else { return nil }
            let manager = LiveFolderManager.shared
            return .pull(id, url: pull.url, PullRequestPreview.card(item: pull, checks: manager.checks(for: pull, tab: id), now: now), waits: manager.reservesChecksSlot(for: pull, tab: id))
        }
    }

    /// `age`: read less long ago than that, it stays.
    private func read(_ kind: SidebarTabPreview, _ item: SidebarItem, ifOlderThan age: TimeInterval) {
        guard let at = previewed(item) else { return }
        let profile = store.profilePath(item: item.id)
        switch kind {
        case .gmail: if let feed = GmailPreview.feedURL(for: at.url) { shared.readMail(feed, profile: profile) }
        case .calendar: LiveCalendarClient.shared.refresh(favorite: at.url, profilePath: profile, ifOlderThan: age)
        case .notionCalendar: LiveCalendarClient.shared.refresh(favorite: NotionCalendarPreview.googleCalendar, profilePath: profile, ifOlderThan: age)
        case .outlookMail, .outlookCalendar: OutlookClient.shared.refresh(favorite: at.url, profilePath: profile, ifOlderThan: age)
        case .pullRequest: if let pull = at.pull { LiveFolderManager.shared.fetchChecks(for: pull, tab: item.id) }
        case .recentPages: break
        }
    }

    func run(sitePreview command: ShellCommand) -> Bool {
        if command.title == "close" {
            sitePreview = nil
            return true
        }
        guard let id = command.id, let item = store.item(id), let kind = previewKind(item) else { return false }
        switch command.title {
        // The pointer is on it: the card shows once it has rested there and there is something to show.
        case "hover":
            sitePreview = id
            read(kind, item, ifOlderThan: 60)
        case "refresh": read(kind, item, ifOlderThan: 0)
        case "off":
            sitePreview = nil
            kind.turnOff(&store.settings)
        // In the tab itself; a call opens beside it.
        case "open", "join":
            guard let url = command.url, url.hasPrefix("https://") || url.hasPrefix("http://") else { return false }
            sitePreview = nil
            if command.title == "join" { store.createTab(url: url, window: window, fresh: true) } else {
                store.selectTab(id)
                order("navigate", id: id, text: url)
            }
        default: return false
        }
        return true
    }

    // MARK: Live Calendar

    private func liveCalendar(_ item: SidebarItem) -> (url: String, profile: String?)? {
        guard !incognito, let url = item.tab?.url, CalendarPreview.isCalendar(url), store.isFavorite(item.id) else { return nil }
        return (url, store.profilePath(item: item.id))
    }

    /// SpaceColumnView.liveCalendarMenu.
    func calendarMenu(_ item: SidebarItem) -> ShellState.Row.Calendar? {
        guard let at = liveCalendar(item) else { return nil }
        _ = shared.previewTurn
        let settings = store.settings, state = LiveCalendarClient.shared.state(for: at.url, profilePath: at.profile)
        return .init(on: settings.liveCalendar,
                     status: state?.failed == true ? L10n.tr("Failed to update") : state?.signedOut == true ? L10n.tr("Not signed in") : CalendarPreview.lastFetch(state?.fetched, now: Date()),
                     hover: settings.calendarHoverPreview, countdown: settings.calendarTimeToNextMeeting,
                     link: CalendarPreview.LinkTiming.allCases.map { .init(id: $0.rawValue, title: $0.title, on: settings.calendarMeetingLink == $0 ? true : nil) })
    }

    func countdown(_ item: SidebarItem) -> String? {
        guard store.settings.liveCalendar, store.settings.calendarTimeToNextMeeting, let at = liveCalendar(item) else { return nil }
        _ = shared.previewTurn
        return CalendarPreview.timeToNext(in: LiveCalendarClient.shared.state(for: at.url, profilePath: at.profile)?.events ?? [], now: Date())
    }

    /// A Calendar favorite's Live Calendar ▸.
    func act(calendar what: String, _ item: SidebarItem) -> Bool {
        guard let at = liveCalendar(item) else { return false }
        switch what {
        case "on": store.settings.liveCalendar = true
        case "refresh": LiveCalendarClient.shared.refresh(favorite: at.url, profilePath: at.profile)
        case "hover": store.settings.calendarHoverPreview.toggle()
        case "countdown": store.settings.calendarTimeToNextMeeting.toggle()
        default:
            guard let timing = CalendarPreview.LinkTiming(rawValue: what) else { return false }
            store.settings.calendarMeetingLink = timing
        }
        return true
    }

    /// The meeting to join now, beside the first Calendar favorite of the space that has one (MeetingReminder).
    private var meetingNow: (item: UUID, event: CalendarPreview.Event)? {
        guard !incognito, little == nil, store.settings.liveCalendar, let space = store.space(store.focusedSpaceID) else { return nil }
        _ = shared.previewTurn
        for item in store.favoriteTabs(in: space) {
            guard let at = liveCalendar(item), let events = LiveCalendarClient.shared.state(for: at.url, profilePath: at.profile)?.events,
                  let event = CalendarPreview.meetingToJoin(in: events, now: Date(), timing: store.settings.calendarMeetingLink, dismissed: LiveCalendarClient.shared.dismissed) else { continue }
            return (item.id, event)
        }
        return nil
    }
    var meetingState: DesktopMeetingCard? { meetingNow.map { DesktopMeetingCard($0.item, $0.event, now: Date()) } }

    func run(meeting command: ShellCommand) -> Bool {
        guard let (_, event) = meetingNow, command.title == "join" || command.title == "dismiss" else { return false }
        LiveCalendarClient.shared.dismiss(event)
        if command.title == "join", let url = event.meetingURL { store.createTab(url: url, window: window, fresh: true) }
        return true
    }

    /// Join Meeting: the call on now, else the next one today.
    func joinNextMeeting() {
        guard let url = LiveCalendarClient.shared.nextCall()?.meetingURL else { return toast(L10n.desktop("No meeting to join today")) }
        store.createTab(url: url, window: window, fresh: true)
    }
}
