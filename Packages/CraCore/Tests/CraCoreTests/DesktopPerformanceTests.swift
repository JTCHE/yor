@testable import CraCore
import Foundation
import Testing

struct DesktopPerformanceTests {
    /// As perf_watch.cc writes it.
    static let told = #"{"passes":{"buckets":[5,3,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0],"count":9,"totalMs":310.5,"maxMs":300.0},"processes":[{"pid":10,"kind":"browser","cpu":1000.0,"memory":209715200.0},{"pid":11,"kind":"renderer","cpu":50.5,"memory":1e8},{"pid":12,"kind":"gpu"}]}"#

    private func report(_ change: (inout PerfState) -> Void = { _ in }) throws -> PerfReport {
        let sample = try #require(DesktopPerformance.Sample(Self.told))
        var state = PerfState(), table = PerfProcessTable()
        state.addPasses(sample.passes)
        _ = table.update(sample.readings, atNs: 1)
        state.processes = table.update(sample.readings, atNs: 5_000_000_001)
        change(&state)
        return state.report(generatedAt: .distantPast, session: .init(id: "a", launch: 0, startedAt: Date(timeIntervalSince1970: 0), uptimeSeconds: 600, craVersion: "0.1.0", chromiumVersion: "159",
                                                                      onboarding: false, firstLaunchAt: nil, previous: nil, writesFiles: false), selfCost: .init())
    }
    private func rows(_ report: PerfReport?, _ settings: AppSettings = .init()) -> [DesktopSettings.Row] { DesktopPerformance.sections(settings, report: report, time: { "\(Int($0.timeIntervalSince1970))" }).flatMap(\.rows) }

    @Test func theEnginesNumbersAreRead() throws {
        let sample = try #require(DesktopPerformance.Sample(Self.told))
        #expect(sample.passes.count == 9 && sample.passes.maxMs == 300)
        #expect(sample.readings.map(\.kind) == [.browser, .renderer, .gpu] && sample.readings[0].cpuNs == 1_000_000_000 && sample.readings[2].footprintBytes == nil)
        #expect(DesktopPerformance.Sample("{}") == nil)
    }

    @Test func thePageShowsThem() throws {
        let shown = try rows(report { state in
            _ = state.pass(ms: 300, endedAt: 60, mode: "default")
            _ = state.pass(ms: 1500, endedAt: 90, mode: "default")
            state.count(.rendererTerminated, key: "crashed", at: 70, site: "example.com")
        })
        func row(_ id: String) -> DesktopSettings.Row? { shown.first { $0.id == id } }
        #expect(row("perfStalls")?.note == "2" && row("perfFreezes")?.note == "1" && row("perfLongest")?.note == "1.5 s")
        #expect(row("perf-browser")?.note == "0.0 % CPU · 200 MB" && row("perf-gpu")?.note == "not available")
        #expect(row("perf-freezes") != nil && row("perf-crashes") != nil)
        #expect((0 ..< 3).map { row("perfEvent\($0)")?.note } == ["90", "70", "60"] && row("perfEvent1")?.detail == "example.com")
        #expect(!shown.contains { "\($0.title) \($0.detail)".contains("Mac") })
    }

    @Test func offItSaysSoAndMeasuresNothing() throws {
        var off = AppSettings()
        #expect(off.perfRecording && DesktopSettings.setting("perfRecording", to: "off", in: off)?.perfRecording == false)
        off.perfRecording = false
        #expect(try rows(report(), off).map(\.id) == ["perfRecording", "perfHidesSiteNames"])
    }

    @Test func theSummaryNamesNoSite() throws {
        let text = DesktopPerformance.summary(try report { $0.count(.rendererTerminated, key: "crashed", at: 70, site: "example.com") })
        #expect(text.contains("renderer ×1") && text.contains("rendererTerminated: crashed ×1") && !text.contains("example.com"))
    }
}
