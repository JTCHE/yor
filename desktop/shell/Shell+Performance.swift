import CraCore
import Foundation
import Observation

/// Yor's own performance, recorded on this computer (Perf/PerfRecorder.swift on the Mac): the engine times the browser's thread and
/// each process (perf_watch.cc), this keeps the numbers of the session, in memory. They leave it with Export Diagnostics alone.
@MainActor @Observable
final class PerformanceRecorder {
    /// What Settings shows; nil with nothing measured yet, or the recording off.
    private(set) var report: PerfReport?
    @ObservationIgnored private var state = PerfState()
    @ObservationIgnored private var table = PerfProcessTable()
    @ObservationIgnored private var loading: [UUID: TimeInterval] = [:]
    @ObservationIgnored private let id = String(UUID().uuidString.prefix(8)).lowercased()
    @ObservationIgnored private(set) var on = false
    @ObservationIgnored private var turn = 0

    func start(_ on: Bool, _ shared: Shared) {
        guard on != self.on else { return }
        self.on = on
        turn += 1
        shared.tellEngine("perf", n: on ? 1 : 0)
        if on { ask(shared, turn: turn) } else { clear() }
    }

    private func ask(_ shared: Shared, turn: Int) {
        guard on, turn == self.turn else { return }
        // Behind the other applications it rests, as on the Mac.
        if !PerfPause.pauses(active: shared.inFront, onScreen: shared.inFront, displaysAsleep: false) { shared.tellEngine("perfSample") }
        Task { @MainActor [weak self, weak shared] in
            try? await Task.sleep(for: .seconds(DesktopPerformance.interval))
            if let self, let shared { self.ask(shared, turn: turn) }
        }
    }

    func clear() {
        (state, table, loading) = (PerfState(), PerfProcessTable(), [:])
        if report != nil { report = nil }
    }

    private func seconds(_ shared: Shared) -> Double { Date().timeIntervalSince(shared.started) }
    /// Its host alone, and none of an incognito window's.
    private func site(_ id: UUID?, _ shared: Shared) -> String? { id.flatMap { shared.store.isIncognito(item: $0) ? nil : shared.store.item($0)?.tab }.flatMap { CraLog.host($0.url) } }

    func sampled(_ sample: DesktopPerformance.Sample, _ shared: Shared) {
        guard on else { return }
        state.addPasses(sample.passes)
        state.processes = table.update(sample.readings, atNs: DispatchTime.now().uptimeNanoseconds)
        let free = (try? FileManager.default.attributesOfFileSystem(forPath: AppPaths.supportDir.path))?[.systemFreeSize] as? NSNumber
        state.system = .init(cpuPct: nil, memoryPressure: .unknown, thermalState: "unknown", lowPowerMode: shared.savesPower, freeDiskBytes: free?.int64Value)
        let tabs = shared.store.allTabs().map(\.id)
        state.tabs = .init(tabs: tabs.count, live: tabs.filter { shared.pages[$0] != nil && !shared.sleep.isAsleep($0) }.count, visible: shared.windows.values.filter { $0.shownPage != nil }.count,
                           slept: tabs.filter(shared.sleep.isAsleep).count, incognito: shared.windows.values.filter(\.incognito).count, windows: shared.windows.count)
        tell(shared)
    }

    func stalled(_ ms: Int, _ shared: Shared) {
        guard on else { return }
        state.visibleSite = site(shared.current?.shownPage, shared)
        if let stall = state.pass(ms: Double(ms), endedAt: seconds(shared), mode: "default"), stall.kind != .stall { CraLog.note("perf: main thread blocked \(ms) ms") }
    }

    /// Each order of the engine, before it is run: page loads and crashes.
    func saw(_ command: ShellCommand, _ shared: Shared) {
        guard on, let id = command.id else { return }
        switch command.do {
        case .pageNav:
            let now = ProcessInfo.processInfo.systemUptime
            if command.on == true { if loading[id] == nil { loading[id] = now } } else if let since = loading.removeValue(forKey: id) { state.time(.pageLoad, ms: (now - since) * 1000) }
        case .pageEnded:
            loading[id] = nil
            state.count(.rendererTerminated, key: command.text ?? "", at: seconds(shared), site: site(id, shared))
        case .pageGone, .closeTab: loading[id] = nil
        default: break
        }
    }

    private func tell(_ shared: Shared) {
        let now = Date()
        report = state.report(generatedAt: now, session: .init(id: id, launch: 0, startedAt: shared.started, uptimeSeconds: now.timeIntervalSince(shared.started),
                                                               craVersion: shared.updates.version?.description ?? "", chromiumVersion: shared.engineVersion ?? "", onboarding: false,
                                                               firstLaunchAt: nil, previous: nil, writesFiles: false), selfCost: .init())
    }

    /// perf.json, for Export Diagnostics.
    var file: String? { report.flatMap { try? PerfReport.encoder().encode($0) }.map { String(decoding: $0, as: UTF8.self) } }
}

extension Shell {
    func run(performance pick: DesktopPerformance.Pick) {
        switch pick {
        case .export: exportDiagnostics()
        case .copy:
            guard let report = shared.performance.report else { return }
            order("copy", text: DesktopPerformance.summary(report))
            toast(L10n.tr("Copied"))
        case .clear: ask(.clearPerformance) { [shared] n, _ in if n == 0 { shared.performance.clear() } }
        }
    }
}
