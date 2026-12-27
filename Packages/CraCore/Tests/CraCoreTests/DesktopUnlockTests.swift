import CraCore
import Foundation
import Testing

struct DesktopUnlockTests {
    /// Only a yes of the system's opens: whatever goes wrong leaves the space locked.
    @Test func onlyTheRightPasswordOpens() {
        #expect(DesktopUnlock.pkcheck(ended: 0) == .opened && DesktopUnlock.pkexec(ended: 0) == .opened)
        for status: Int32 in [1, 2, 3, 9, 15, 126, 127, 255, -1] {
            #expect(DesktopUnlock.pkcheck(ended: status) != .opened && DesktopUnlock.pkexec(ended: status) != .opened, "\(status)")
        }
        #expect(DesktopUnlock.pkcheck(ended: 3) == .refused && DesktopUnlock.pkcheck(ended: 2) == .cannotAsk)
        #expect(DesktopUnlock.pkcheck(ended: 127) == nil, "our action isn't installed: asked with pkexec")
        #expect(DesktopUnlock.pkexec(ended: 126) == .refused && DesktopUnlock.pkexec(ended: 127) == .cannotAsk)
    }

    @Test func polkitIsToldThisProcess() {
        let stat = "4242 (yor (a) b) S 1 4242 4242 0 -1 4194560 100 0 0 0 5 3 0 0 20 0 30 0 987654 1000 200 18446744073709551615"
        #expect(DesktopUnlock.startTime(stat: stat) == "987654")
        #expect(DesktopUnlock.startTime(stat: "") == nil && DesktopUnlock.startTime(stat: "1 (a) S 1") == nil)
        #expect(DesktopUnlock.pkcheck(process: 4242, start: "987654", user: 1000)
            == ["--action-id", "com.yorbrowser.yor.unlock-space", "--process", "4242,987654,1000", "--allow-user-interaction"])
    }

    #if DEBUG
    /// The installed Yor takes no answer but the system's: a released one doesn't have this at all (shell_test released).
    @Test func aTestsAnswerIsOnlyForATest() {
        #expect(DesktopUnlock.testAnswer(["CRA_TEST_UNLOCK": "yes"]) == nil)
        #expect(DesktopUnlock.testAnswer(["CRA_TEST_UNLOCK": "yes", "CRA_DATA_DIR": "/tmp/x"]) == .opened)
        #expect(DesktopUnlock.testAnswer(["CRA_TEST_UNLOCK": "maybe", "CRA_DATA_DIR": "/tmp/x"]) == nil && DesktopUnlock.testAnswer(["CRA_DATA_DIR": "/tmp/x"]) == nil)
    }
    #endif

    @Test func commandsBehindTheLock() {
        func does(_ id: String, liveFolder: Bool = false, hasMeeting: Bool = false) -> DesktopUnlock.Command { DesktopUnlock.command(id, liveFolder: liveFolder, hasMeeting: hasMeeting) }
        #expect(does("resetSpaceTabs") == .waits && does("newFolder") == .waits && does("liveFolderPlugin:cra.rss", liveFolder: true) == .waits)
        #expect(does("openPasswords") == .asks && does("newTab") == .runs && does("nextSpace") == .runs)
        #expect(does("joinNextMeeting") == .runs && does("joinNextMeeting", hasMeeting: true) == .asks, "with none, it only says so")
    }

    @Test func aLittleWindowGoesWithTheSpaceItCameFrom() {
        let (tab, opener, asked, inUse) = (UUID(), UUID(), UUID(), UUID())
        func origin(outside: Bool = false, tab: UUID? = nil, opener: UUID? = nil, asked: UUID? = nil, locked: UUID? = nil) -> UUID? {
            DesktopUnlock.origin(outside: outside, tab: tab, opener: opener, asked: asked, inUse: inUse) { $0 == locked }
        }
        #expect(origin(tab: tab, opener: opener, asked: asked) == tab && origin(opener: opener, asked: asked) == opener)
        #expect(origin(asked: asked) == asked && origin() == inUse)
        #expect(origin(outside: true, asked: asked) == nil && origin(tab: tab, locked: tab) == nil)
    }

    @Test func itLocksWhenTheComputerSlept() {
        #expect(DesktopUnlock.slept(behind: .seconds(400), before: .seconds(100)))
        #expect(!DesktopUnlock.slept(behind: .milliseconds(100_050), before: .seconds(100)) && !DesktopUnlock.slept(behind: .zero, before: .zero))
    }

    @Test func onlyWhatWasJustOpenedAsks() {
        let now = Date(timeIntervalSince1970: 1_790_000_000)
        #expect(DesktopUnlock.asksFor(opened: now.addingTimeInterval(-1), empty: false, now: now))
        #expect(!DesktopUnlock.asksFor(opened: now.addingTimeInterval(-60), empty: false, now: now) && !DesktopUnlock.asksFor(opened: now, empty: true, now: now))
    }

    @Test func whoCannotBeAskedHearsWhatOpensIt() {
        let said = DesktopDialog.cannotUnlock("Family")
        #expect(said.message.contains("“Family”") && said.message.contains("Remove Space Lock") && said.actions.buttons.count == 1)
    }
}
