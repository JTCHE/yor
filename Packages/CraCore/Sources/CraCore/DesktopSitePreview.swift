import Foundation

/// The card beside a favorite or a pinned tab on Windows and Linux (UI/Sidebar/FavoritePreviewCard.swift): its site's unread
/// mail, its day, its recent pages or its pull request, as the interface draws it.
public struct DesktopSitePreview: Encodable, Equatable, Sendable {
    public enum Kind: String, Encodable, Sendable { case mails, pages, day, empty, signIn, pull }
    public struct Row: Encodable, Equatable, Sendable {
        public var title: String
        /// A mail's subject and first words.
        public var subject: String?
        public var text: String?
        public var age: String?
        public var url: String?
    }
    public struct Event: Encodable, Equatable, Sendable {
        public var title: String
        public var time: String
        public var top: Double
        public var height: Double
        public var column: Int
        public var columns: Int
        public var past: Bool
        /// Under half an hour: its title and time on one line.
        public var compact: Bool
        public var url: String?
        public var join: String?
    }
    public struct Plus: Encodable, Equatable, Sendable {
        public var title: String
        public var url: String
    }
    /// The gear's menu.
    public struct Gear: Encodable, Equatable, Sendable {
        public var fetched: String
        public var off: String
    }
    public struct Pull: Encodable, Equatable, Sendable {
        public enum Checks: String, Encodable, Sendable { case passed, failed, pending }
        public struct Label: Encodable, Equatable, Sendable {
            public var name: String
            public var color: String?
            public var ink: String?
        }
        public var url: String
        public var line: String
        public var draft: Bool
        /// The row of its state is there, and room in it for the checks that are on their way.
        public var states: Bool
        public var waits: Bool
        public var checks: Checks?
        public var done: String?
        public var comments: Int?
        public var tasks: String?
        public var failing: [String]
        public var more: String?
        public var labels: [Label]
        public var extra: Int?
    }

    public var id: UUID
    public var kind: Kind
    /// A pinned tab's: right of the sidebar, level with its row; a favorite's hangs from its tile.
    public var beside: Bool
    public var height: Double?
    public var text: String?
    /// Under Gmail's line.
    public var leaf: Bool?
    public var url: String?
    public var rows: [Row]?
    public var hours: [String]?
    public var events: [Event]?
    /// The current time's line, and how far down the card opens.
    public var now: Double?
    public var scroll: Double?
    public var plus: Plus?
    public var gear: Gear?
    public var pull: Pull?

    private typealias M = FavoritePreviewMetrics

    private init(_ id: UUID, _ kind: Kind, beside: Bool) { (self.id, self.kind, self.beside) = (id, kind, beside) }

    /// GmailPreviewView: `compose` is the ＋'s page.
    public static func mails(_ id: UUID, beside: Bool, _ inbox: GmailPreview.Inbox, compose: String?, now: Date) -> Self {
        guard !inbox.mails.isEmpty else {
            var card = Self(id, .empty, beside: beside)
            (card.text, card.leaf) = (GmailPreview.emptyText, true)
            return card
        }
        var card = Self(id, .mails, beside: beside)
        card.rows = inbox.mails.map { .init(title: $0.from, subject: $0.subject, text: $0.snippet, age: $0.received.map { GmailPreview.age(of: $0, now: now) }, url: $0.link) }
        card.height = min(Double(inbox.mails.count) * (Double(M.mailRowHeight) + 1) - 1, Double(M.maxHeight))
        card.plus = compose.map { .init(title: L10n.tr("New Email"), url: $0) }
        return card
    }

    /// RecentPagesPreviewView: room under the last row for the ＋, which never sits on a row's time.
    public static func pages(_ id: UUID, beside: Bool, site: RecentPagesPreview.Site, _ pages: [RecentPagesPreview.Page], now: Date) -> Self {
        guard !pages.isEmpty else {
            var card = Self(id, .empty, beside: beside)
            card.text = site.emptyText
            return card
        }
        var card = Self(id, .pages, beside: beside)
        card.rows = pages.map { .init(title: $0.title, age: GmailPreview.age(of: $0.lastVisit, now: now), url: $0.url) }
        card.height = min(Double(pages.count) * (Double(M.pageRowHeight) + 1) - 1 + Double(M.buttonSize + M.buttonInset), Double(M.maxHeight))
        card.plus = .init(title: site.newLabel, url: site.newURL)
        return card
    }

    /// `url`: the page to sign in on.
    public static func signIn(_ id: UUID, beside: Bool, text: String, url: String) -> Self {
        var card = Self(id, .signIn, beside: beside)
        (card.text, card.url) = (text, url)
        return card
    }

    /// CalendarPreviewView's timeline. `opens`: where a click on an event goes instead of its own page.
    public static func day(_ id: UUID, beside: Bool, _ events: [CalendarPreview.Event], fetched: Date?, newEvent: String?, turnOff: String, opens: String? = nil,
                           now: Date, calendar: Calendar = .current) -> Self {
        var card = Self(id, .day, beside: beside)
        card.height = Double(M.calendarHeight)
        card.hours = (0..<24).map(CalendarPreview.hourLabel)
        card.events = CalendarPreview.layout(events, day: now, calendar: calendar, hourHeight: M.hourHeight).map { p in
            let past = p.event.end <= now
            return .init(title: p.event.title, time: CalendarPreview.timeRange(p.event), top: Double(p.top), height: Double(p.height), column: p.column, columns: p.columns,
                         past: past, compact: p.height < 30, url: opens ?? p.event.link, join: past ? nil : p.event.meetingURL)
        }
        card.now = now.timeIntervalSince(calendar.startOfDay(for: now)) / 3600 * Double(M.hourHeight)
        card.scroll = Double(CalendarPreview.initialScroll(now: now, calendar: calendar, hourHeight: M.hourHeight))
        card.plus = newEvent.map { .init(title: L10n.tr("New Event"), url: $0) }
        card.gear = .init(fetched: CalendarPreview.lastFetch(fetched, now: now), off: turnOff)
        return card
    }

    /// PullRequestPreviewView. `waits`: its checks are on their way, or here.
    public static func pull(_ id: UUID, url: String, _ card: PullRequestPreview.Card, waits: Bool) -> Self {
        func css(_ c: RGB?) -> String? { c.map(DesktopPalette.css) }
        var shown = Self(id, .pull, beside: true)
        shown.text = card.title
        shown.pull = Pull(url: url, line: (["\(card.repo)#\(card.number)"] + [card.author, card.age.map { L10n.tr("Updated \($0)") }].compactMap(\.self)).joined(separator: " · "),
                          draft: card.draft, states: card.showsStatusRow(reservingChecks: waits), waits: waits,
                          checks: card.checks.map { $0.state == .passed ? .passed : $0.state == .failed ? .failed : .pending }, done: card.checks.map { "\($0.passed)/\($0.total)" },
                          comments: card.commentCount, tasks: card.tasks.map { "\($0.done)/\($0.total)" }, failing: card.failing,
                          more: card.extraFailing > 0 ? L10n.tr("and \(card.extraFailing) more") : nil,
                          labels: card.labels.map { .init(name: $0.name, color: css($0.color), ink: css($0.textColor)) }, extra: card.extraLabels > 0 ? card.extraLabels : nil)
        return shown
    }
}

/// The card beside a Calendar favorite as its meeting comes (MeetingReminderView).
public struct DesktopMeetingCard: Encodable, Equatable, Sendable {
    /// The favorite it hangs from.
    public var id: UUID
    public var title: String
    public var time: String

    public init(_ id: UUID, _ event: CalendarPreview.Event, now: Date) {
        (self.id, title) = (id, event.title)
        let seconds = Int(event.start.timeIntervalSince(now)), range = CalendarPreview.timeRange(event)
        time = seconds <= 0 ? L10n.tr("Now · \(range)") : L10n.tr("In \(max(1, Int(ceil(Double(seconds) / 60)))) min · \(range)")
    }
}
