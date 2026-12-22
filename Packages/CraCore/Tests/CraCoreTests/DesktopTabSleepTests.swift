import Foundation
import Testing
@testable import CraCore

@Suite("Tabs put to sleep on Windows and Linux")
struct DesktopTabSleepTests {
    let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
    let clear = DesktopTabSleep.Answer(typed: "", beforeUnload: "")
    func at(_ minutes: Double) -> Date { start.addingTimeInterval(minutes * 60) }

    /// `count` pages out of sight, the first the longest, and one on screen.
    func made(_ count: Int) -> (sleep: DesktopTabSleep, ids: [UUID], shown: UUID) {
        var sleep = DesktopTabSleep()
        let ids = (0..<count).map { _ in UUID() }, shown = UUID()
        _ = sleep.shows([shown], now: start)
        sleep.loaded(shown, url: "https://shown.example/", now: start)
        for (i, id) in ids.enumerated() { sleep.loaded(id, url: "https://site\(i).example/", now: at(Double(i))) }
        return (sleep, ids, shown)
    }
    func asks(_ sleep: inout DesktopTabSleep, _ policy: TabSleepPolicy, _ ids: [UUID], _ now: Date, keeps: String = "-", facts: (UUID) -> DesktopTabSleep.Facts = { _ in .init() }) -> [UUID] {
        sleep.asks(policy, in: Set(ids), now: now, keepsActive: { $0.contains(keeps) }, facts: facts)
    }

    @Test("After four hours, but for the ten used last; shown again, it wakes")
    func fourHours() {
        var (sleep, ids, shown) = made(12)
        let all = ids + [shown]
        #expect(asks(&sleep, .timer(.fourHours), all, at(200)) == [])
        #expect(asks(&sleep, .timer(.fourHours), all, at(300)) == Array(ids.prefix(3)))
        #expect(sleep.answered(ids[0], clear, now: at(300), facts: .init()) == true)
        #expect(sleep.slept(ids[0], true, now: at(300)) == true)
        #expect(sleep.isAsleep(ids[0]))
        #expect(sleep.shows([ids[0]], now: at(301)) == [ids[0]])
        #expect(!sleep.isAsleep(ids[0]))
        #expect(sleep.shows([shown], now: at(302)) == [])
    }

    @Test("What a page would lose keeps it awake, and it is asked again ten minutes later",
          arguments: [("typed", "", []), (nil, "", []), ("", "beforeunload", []), ("", "", ["has an active WebRTC connection"]), ("", "", ["has notification permission"])] as [(String?, String?, [String])])
    func refusals(typed: String?, before: String?, reasons: [String]) {
        var (sleep, ids, _) = made(1)
        let policy = TabSleepPolicy.timer(.fifteenMinutes)
        #expect(asks(&sleep, policy, ids, at(20)) == ids)
        #expect(sleep.answered(ids[0], .init(typed: typed, beforeUnload: before, reasons: reasons), now: at(20), facts: .init()) == false)
        #expect(asks(&sleep, policy, ids, at(29)) == [])
        #expect(asks(&sleep, policy, ids, at(30)) == ids)
    }

    @Test("An answer that comes late counts for nothing")
    func late() {
        var (sleep, ids, shown) = made(1)
        let policy = TabSleepPolicy.timer(.fifteenMinutes)
        #expect(sleep.answered(ids[0], clear, now: at(20), facts: .init()) == false)
        _ = asks(&sleep, policy, ids, at(20))
        _ = sleep.shows([ids[0]], now: at(20))
        _ = sleep.shows([shown], now: at(20))
        #expect(sleep.answered(ids[0], clear, now: at(21), facts: .init()) == false)
        _ = asks(&sleep, policy, ids, at(40))
        sleep.loaded(ids[0], url: "https://elsewhere.example/", now: at(40))
        #expect(sleep.answered(ids[0], clear, now: at(40), facts: .init()) == false)
        _ = asks(&sleep, policy, ids, at(41))
        #expect(sleep.answered(ids[0], clear, now: at(41), facts: .init(audible: true)) == false)
        #expect(sleep.answered(ids[0], .init(typed: "", beforeUnload: "", devTools: true), now: at(41), facts: .init()) == false)
    }

    @Test("Loading, in Picture in Picture, in a call or playing, it isn't asked; nor soon after it played",
          arguments: [DesktopTabSleep.Facts(loading: true), .init(pictureInPicture: true), .init(capturing: true), .init(audible: true)])
    func busy(facts: DesktopTabSleep.Facts) {
        var (sleep, ids, _) = made(1)
        #expect(asks(&sleep, .timer(.fifteenMinutes), ids, at(20)) { _ in facts } == [])
        sleep.heard(ids[0], now: at(10))
        #expect(asks(&sleep, .timer(.fifteenMinutes), ids, at(20)) == [])
        #expect(asks(&sleep, .timer(.fifteenMinutes), ids, at(26)) == ids)
    }

    @Test("Short of memory, the three hidden longest, nine when it is critical; a site kept active is last")
    func memory() {
        var (sleep, ids, shown) = made(12)
        var settings = AppSettings()
        #expect(sleep.sweep(.warning, settings, now: at(60)) == nil)
        #expect(sleep.sweep(.normal, settings, now: at(60)) == nil)
        let critical = sleep.sweep(.critical, settings, now: at(60))
        #expect(critical == .memoryPressure(.critical))
        #expect(asks(&sleep, critical!, ids + [shown], at(60), keeps: "site0.") == Array(ids[1...9]))
        settings.tabSleepMemoryLevel = .warning
        #expect(sleep.sweep(.warning, settings, now: at(61)) == nil)
        #expect(sleep.sweep(.warning, settings, now: at(62)) == .memoryPressure(.warning))
        #expect(asks(&sleep, .timer(.fifteenMinutes), ids, at(60), keeps: "example") == [])
    }

    @Test("Chromium may keep a page, and a window keeps no more than its budget of sleeping ones")
    func budget() {
        var (sleep, ids, _) = made(4)
        #expect(sleep.slept(ids[0], false, now: at(20)) == false)
        #expect(!sleep.isAsleep(ids[0]))
        #expect(asks(&sleep, .timer(.fifteenMinutes), ids, at(25)) == Array(ids[1...3]))
        for id in ids[1...3] { #expect(sleep.slept(id, true, now: at(25)) == true) }
        #expect(sleep.closes(in: Set(ids), budget: 1) { _ in .init() } == Array(ids[1...2]))
        #expect(sleep.closes(in: Set(ids), budget: 1) { .init(audible: $0 == ids[1]) } == [ids[2]])
        #expect(sleep.closes(in: Set(ids)) { _ in .init() } == [])
        sleep.gone(ids[1])
        #expect(!sleep.isAsleep(ids[1]))
    }

    @Test("Half an hour out of sight it may be frozen, but for the ten used last and what plays")
    func freezing() {
        var (sleep, ids, shown) = made(13)
        func votes(_ now: Date, player: Set<UUID> = []) -> [UUID: Bool] {
            Dictionary(uniqueKeysWithValues: sleep.votes(in: Set(ids + [shown]), now: now, player: player) { $0.contains("site3.") }.map { ($0.id, $0.on) })
        }
        #expect(votes(at(20)) == [:])
        #expect(votes(at(60), player: [ids[0]]) == [ids[1]: true, ids[2]: true])
        #expect(votes(at(61)) == [ids[0]: true])
        _ = sleep.shows([ids[1]], now: at(62))
        #expect(votes(at(62))[ids[1]] == false)
    }

    @Test("A pass a minute, however often it is asked for")
    func passes() {
        var sleep = DesktopTabSleep()
        #expect(sleep.passes(now: start) == true)
        #expect(sleep.passes(now: at(0.4)) == false)
        #expect(sleep.passes(now: at(1)) == true)
    }
}
