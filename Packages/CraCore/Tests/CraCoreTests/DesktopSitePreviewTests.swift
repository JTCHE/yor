@testable import CraCore
import Foundation
import Testing

struct DesktopSitePreviewTests {
    private let id = UUID()
    private let noon = Calendar.current.date(bySettingHour: 12, minute: 30, second: 0, of: Date(timeIntervalSince1970: 1_790_000_000))!

    @Test func mailsHaveTheirRowsAndWriteANewOne() {
        let mail = GmailPreview.Mail(from: "Ada", subject: "Lunch", snippet: "At one?", received: noon.addingTimeInterval(-3 * 3600), link: "https://mail.google.com/1")
        let one = DesktopSitePreview.mails(id, beside: false, .init(unread: 1, mails: [mail]), compose: "https://mail.google.com/new", now: noon)
        #expect(one.kind == .mails && one.height == 84 && one.plus?.url == "https://mail.google.com/new")
        #expect(one.rows == [.init(title: "Ada", subject: "Lunch", text: "At one?", age: "3h", url: "https://mail.google.com/1")])
        #expect(DesktopSitePreview.mails(id, beside: false, .init(unread: 9, mails: Array(repeating: mail, count: 9)), compose: nil, now: noon).height == 270)
        let none = DesktopSitePreview.mails(id, beside: true, .init(unread: 0, mails: []), compose: nil, now: noon)
        #expect(none.kind == .empty && none.leaf == true && none.text == GmailPreview.emptyText && none.plus == nil)
    }

    @Test func pagesLeaveRoomForThePlus() {
        let page = RecentPagesPreview.Page(title: "Roadmap", url: "https://linear.app/a/1", lastVisit: noon.addingTimeInterval(-120))
        let two = DesktopSitePreview.pages(id, beside: true, site: .linear, [page, page], now: noon)
        #expect(two.kind == .pages && two.beside && two.height == 2 * 37 - 1 + 41.5 && two.rows?.first?.age == "2m" && two.plus?.url == "https://linear.app/new")
        #expect(DesktopSitePreview.pages(id, beside: true, site: .figma, [], now: noon).text == RecentPagesPreview.Site.figma.emptyText)
    }

    @Test func theDayOpensOnTheHour() throws {
        let events = [CalendarPreview.Event(title: "Early", start: noon.addingTimeInterval(-7200), end: noon.addingTimeInterval(-3600), meetingURL: "https://zoom.us/a", link: "https://calendar.google.com/e"),
                      CalendarPreview.Event(title: "Call", start: noon.addingTimeInterval(1800), end: noon.addingTimeInterval(3000), meetingURL: "https://zoom.us/b")]
        let day = DesktopSitePreview.day(id, beside: false, events, fetched: nil, newEvent: "https://calendar.google.com/new", turnOff: "Off", now: noon)
        #expect(day.height == 255 && day.hours?.count == 24 && day.now == 12.5 * 42 && day.scroll == 12 * 42 - 13 && day.gear?.off == "Off")
        let shown = try #require(day.events)
        #expect(shown.map(\.past) == [true, false] && shown.map(\.join) == [nil, "https://zoom.us/b"] && shown.map(\.compact) == [false, true])
        #expect(shown[0].url == "https://calendar.google.com/e" && shown[0].top == 10.5 * 42 && shown[0].height == 42)
        #expect(DesktopSitePreview.day(id, beside: false, events, fetched: nil, newEvent: nil, turnOff: "Off", opens: "https://calendar.notion.so", now: noon).events?.map(\.url) == ["https://calendar.notion.so", "https://calendar.notion.so"])
    }

    @Test func aPullRequestSaysWhereItStands() {
        let card = PullRequestPreview.Card(repo: "a/b", number: "12", title: "Fix it", author: "ada", draft: true, age: nil, checks: .init(state: .failed, passed: 3, total: 5), failing: ["lint"],
                                           extraFailing: 1, commentCount: 4, tasks: nil, labels: [.init(name: "bug", color: RGB(1, 0, 0)), .init(name: "plain", color: nil)], extraLabels: 2)
        let pull = DesktopSitePreview.pull(id, url: "https://github.com/a/b/pull/12", card, waits: true).pull
        #expect(pull?.line == "a/b#12 · ada" && pull?.checks == .failed && pull?.done == "3/5" && pull?.states == true && pull?.comments == 4 && pull?.extra == 2)
        #expect(pull?.more == L10n.tr("and \(1) more") && pull?.labels.map(\.color) == ["rgb(255 0 0)", nil] && pull?.labels.last?.ink == nil)
    }

    @Test func aMeetingSaysWhen() {
        let event = CalendarPreview.Event(title: "Call", start: noon.addingTimeInterval(61), end: noon.addingTimeInterval(1800)), range = CalendarPreview.timeRange(event)
        #expect(DesktopMeetingCard(id, event, now: noon).time == L10n.tr("In \(2) min · \(range)"))
        #expect(DesktopMeetingCard(id, event, now: noon.addingTimeInterval(70)).time == L10n.tr("Now · \(range)"))
    }
}
