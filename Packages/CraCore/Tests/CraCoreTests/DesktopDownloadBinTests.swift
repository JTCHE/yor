@testable import CraCore
import Foundation
import Testing

@Suite struct DesktopDownloadBinTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func report(_ id: UInt32, _ state: DesktopDownloads.Report.State, _ received: Int64 = 0) -> DesktopDownloads.Report {
        .init(id: id, state: state, name: "a.zip", path: "/d/a.zip", received: received, total: 100)
    }
    private func begun() throws -> (DesktopDownloads, DesktopDownloadBin) {
        var all = DesktopDownloads()
        _ = all.report(report(1, .running), now: start)
        return (all, DesktopDownloadBin(try #require(all.live.first), now: start))
    }

    /// Half a minute from its start, or from the last one's end when it ran longer (DownloadHistory.checkBins).
    @Test func standsHalfAMinuteAfterTheLastEnds() throws {
        var (all, bin) = try begun()
        #expect(bin.leaves(live: all.live, now: start + 10) == 20)
        _ = all.report(report(1, .running, 50), now: start + 35)
        #expect(bin.leaves(live: all.live, now: start + 40) == 5)
        _ = all.report(report(1, .paused, 50), now: start + 41)
        #expect(bin.leaves(live: all.live, now: start + 90) == nil)
        let end = report(1, .complete, 100)
        _ = all.report(end, now: start + 100)
        bin.heard(end, ran: true, now: start + 100)
        #expect(bin.leaves(live: all.live, now: start + 101) == 29)
        #expect(bin.leaves(live: all.live, now: start + 130) == 0)
    }

    @Test func oneThatReceivesNothingHoldsNothing() throws {
        let (all, bin) = try begun()
        #expect(bin.leaves(live: all.live, now: start + 31) == 0)
    }

    /// DownloadsTrayMotion.returnsToButton, DownloadBin.hidingTakesBin.
    @Test func seenInTheListOnlyARunningOneComesBack() throws {
        var (all, bin) = try begun()
        #expect(bin.returns(all.live) && bin.isRow(all.listed { _ in true }[0]))
        let end = report(1, .complete, 100)
        _ = all.report(end, now: start + 1)
        bin.heard(end, ran: true, now: start + 1)
        #expect(!bin.returns(all.live) && bin.isRow(all.listed { _ in true }[0]))
        bin.renamed(.init(from: "/d/a.zip", to: "/d/b.zip"))
        #expect(bin.name == "b.zip" && bin.path == "/d/b.zip")
    }
}
