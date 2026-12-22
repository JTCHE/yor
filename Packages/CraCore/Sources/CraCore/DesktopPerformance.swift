import Foundation

/// Settings ▸ System ▸ Performance on Windows and Linux (Perf/PerformancePane.swift on the Mac): what Yor measured of itself since it
/// opened, in the same words, less what only a Mac tells (its temperature, the stack of a freeze).
public enum DesktopPerformance {
    /// What the engine tells every `interval` (cra_desktop/perf_watch.cc).
    public struct Sample: Decodable, Sendable {
        struct Process: Decodable, Sendable {
            var pid: Int32
            var kind: PerfProcessKind
            /// Milliseconds of the processor's since it started, and bytes.
            var cpu: Double?
            var memory: Double?
        }
        public var passes: LogHistogram
        var processes: [Process]

        public init?(_ text: String) {
            guard let read = try? JSONDecoder().decode(Self.self, from: Data(text.utf8)) else { return nil }
            self = read
        }
        public var readings: [PerfProcessReading] {
            processes.map { each in
                .init(pid: each.pid, kind: each.kind, cpuNs: each.cpu.map { UInt64(max(0, $0) * 1e6) }, footprintBytes: each.memory.map { Int64(max(0, min($0, 1e15))) },
                      diskReadBytes: nil, diskWriteBytes: nil, wakeups: nil)
            }
        }
    }
    public static let interval = 5.0
    /// Settings' rows that act.
    public enum Pick: String, CaseIterable, Sendable { case export = "perfExport", copy = "perfCopy", clear = "perfClear" }

    public static func sections(_ settings: AppSettings, report: PerfReport?, time: (Date) -> String = clock) -> [DesktopSettings.Section] {
        var out: [DesktopSettings.Section] = [
            .init(title: nil, rows: [.init(id: "perfRecording", title: L10n.tr("Record performance"), detail: L10n.tr("Yor measures itself on this computer: freezes, CPU and memory per process, page loads."),
                                          value: settings.perfRecording ? "on" : "off")],
                  footnote: settings.perfRecording ? L10n.tr("Nothing leaves the computer unless you export it with Help ▸ Export Diagnostics.") : L10n.tr("Recording is off: no samples, no timers, nothing written."))]
        if settings.perfRecording, let r = report {
            func card(_ title: String, _ rows: [(id: String, title: String, detail: String, note: String)], footnote: String? = nil) {
                guard !rows.isEmpty else { return }
                out.append(.init(title: title, rows: rows.map { .init(id: $0.id, title: $0.title, detail: $0.detail, value: "", note: $0.note) }, footnote: footnote))
            }
            card(L10n.tr("Findings"), findings(r).map { ($0.id, $0.title, $0.detail, "") })
            let m = r.mainThread, none = "–"
            card(L10n.tr("Main thread"), [
                ("perfStalls", L10n.tr("Stalls of ¼ s or more"), "", "\(m.freezes)"),
                ("perfFreezes", L10n.tr("Freezes of 1 s or more"), "", "\(m.longFreezes)"),
                ("perfLongest", L10n.tr("Longest freeze"), "", m.longestFreezeMs > 0 ? PerfInsights.duration(m.longestFreezeMs) : none),
                ("perfTypical", L10n.tr("Typical pass (99 %)"), "", PerfInsights.duration(m.passes.percentile(0.99))),
            ])
            card(L10n.tr("Processes"), r.processes.filter { $0.count > 0 }.map { g in
                ("perf-\(g.kind.rawValue)", label(g.kind) + (g.count > 1 ? " ×\(g.count)" : ""), "",
                 g.available ? "\(String(format: "%.1f", g.cpuPct)) % CPU · \(PerfInsights.bytes(g.footprintBytes))" : L10n.tr("not available"))
            })
            if let s = r.system {
                card(L10n.tr("Computer"), [("perfPower", L10n.tr("Power saving mode"), "", s.lowPowerMode ? L10n.tr("On") : L10n.tr("Off")),
                                           ("perfDisk", L10n.tr("Free disk"), "", s.freeDiskBytes.map(PerfInsights.bytes) ?? none)])
            }
            var tabs: [(id: String, title: String, detail: String, note: String)] = []
            if let t = r.tabs.latest { tabs.append(("perfTabs", L10n.tr("Tabs"), "", L10n.tr("\(t.tabs) · \(t.live) loaded · \(t.slept) asleep"))) }
            if let h = r.timings[PerfMetric.pageLoad.rawValue], h.count > 0 {
                tabs.append(("perfPageLoad", L10n.tr("Page load"), "", L10n.tr("\(PerfInsights.duration(h.percentile(0.5))) typical · \(PerfInsights.duration(h.percentile(0.95))) slow")))
            }
            card(L10n.tr("Tabs"), tabs)
            let events = events(r, time: time)
            card(L10n.tr("Events"), events.isEmpty ? [("perfNoEvents", L10n.tr("Nothing has happened this session: no stalls or crashed pages."), "", "")] : events)
        }
        out.append(.init(title: L10n.tr("Export"), rows: [.init(id: "perfHidesSiteNames", title: L10n.tr("Hide site names"), detail: "", value: settings.perfHidesSiteNames ? "on" : "off")],
                         footnote: L10n.tr("Sites in the exported files become site-1, site-2… in every file, logs included. Copy Summary never names a site."),
                         buttons: [.init(value: Pick.export.rawValue, title: L10n.tr("Export Diagnostics…"))]
                             + (settings.perfRecording && report != nil ? [.init(value: Pick.copy.rawValue, title: L10n.tr("Copy Summary"))] : []) + [.init(value: Pick.clear.rawValue, title: L10n.tr("Clear…"))]))
        return out
    }

    public static func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }

    private static func label(_ kind: PerfProcessKind) -> String {
        switch kind {
        case .browser: "Yor"
        case .renderer: L10n.tr("Pages")
        case .gpu: L10n.tr("GPU")
        case .utility: L10n.tr("Network, storage, audio")
        case .other: L10n.tr("Other")
        }
    }

    /// PerfInsights', of which this computer knows the facts, in words that don't say "the Mac".
    static func findings(_ r: PerfReport) -> [(id: String, title: String, detail: String)] {
        let m = r.mainThread
        return r.insights.compactMap { found in
            switch found.id {
            case "freezes": ("perf-freezes", m.longFreezes == 1 ? L10n.tr("Yor froze once for a second or more") : L10n.tr("Yor froze \(m.longFreezes) times for a second or more"),
                             L10n.tr("The longest lasted \(PerfInsights.duration(m.longestFreezeMs))."))
            case "stalls": ("perf-stalls", L10n.tr("Frequent short stalls"), L10n.tr("\(m.freezes) pauses of a quarter second or more since Yor opened."))
            case "renderer-crashes":
                { n in ("perf-crashes", n == 1 ? L10n.tr("A page stopped (“Aw, Snap!”)") : L10n.tr("\(n) pages stopped (“Aw, Snap!”)"), L10n.tr("A page's process crashed, ran out of memory or was ended.")) }(
                    r.counters[PerfCounter.rendererTerminated.rawValue]?.values.reduce(0, +) ?? 0)
            case "low-power": ("perf-power", L10n.tr("Power saving mode is on"), L10n.tr("Video and scrolling may be less smooth."))
            case "low-disk": ("perf-disk", L10n.tr("The disk is almost full"), L10n.tr("\(PerfInsights.bytes(r.system?.freeDiskBytes ?? 0)) free. Chromium's caches and swap need room."))
            case "footprint": ("perf-memory", L10n.tr("Yor uses \(PerfInsights.bytes(r.processes.reduce(0) { $0 + $1.footprintBytes })) of memory"),
                               L10n.tr("Settings ▸ System ▸ Environment can put the tabs you don’t use to sleep sooner."))
            default: nil
            }
        }
    }

    /// Stalls and crashed pages, newest first.
    static func events(_ r: PerfReport, time: (Date) -> String) -> [(id: String, title: String, detail: String, note: String)] {
        var rows = r.mainThread.recent.map { s in
            (at: s.at, title: s.kind == .stall ? L10n.tr("Stall \(PerfInsights.duration(s.ms))") : L10n.tr("Freeze \(PerfInsights.duration(s.ms))"), detail: s.site ?? "")
        }
        rows += r.events.filter { $0.kind == "renderer" }.map { ($0.at, L10n.tr("Page process \($0.detail)"), $0.site ?? "") }
        return rows.sorted { $0.at > $1.at }.prefix(50).enumerated().map { n, row in ("perfEvent\(n)", row.title, row.detail, time(r.session.startedAt.addingTimeInterval(row.at))) }
    }

    /// Copy Summary: a few lines to paste into a report, without a site's name.
    public static func summary(_ r: PerfReport) -> String {
        let m = r.mainThread
        var lines = ["Yor \(r.session.craVersion), Chromium \(r.session.chromiumVersion), up \(Int(r.session.uptimeSeconds / 60)) min",
                     "Main thread: \(m.freezes) freezes ≥250 ms (\(m.longFreezes) ≥1 s, \(m.hangs) ≥2 s), longest \(PerfInsights.duration(m.longestFreezeMs)); p99 pass \(PerfInsights.duration(m.passes.percentile(0.99)))"]
        lines += r.processes.filter { $0.count > 0 }.map { "\($0.kind.rawValue) ×\($0.count): \(String(format: "%.1f", $0.cpuPct)) % CPU, \(PerfInsights.bytes($0.footprintBytes))" }
        if let t = r.tabs.latest { lines.append("Tabs: \(t.tabs), \(t.live) loaded, \(t.slept) asleep, \(t.windows) window\(t.windows == 1 ? "" : "s")") }
        if let h = r.timings[PerfMetric.pageLoad.rawValue], h.count > 0 {
            lines.append("page load: median \(PerfInsights.duration(h.percentile(0.5))), p95 \(PerfInsights.duration(h.percentile(0.95))) (\(h.count))")
        }
        for (counter, keys) in r.counters.sorted(by: { $0.key < $1.key }) where !keys.isEmpty {
            lines.append("\(counter): " + keys.sorted { $0.key < $1.key }.map { "\($0.key) ×\($0.value)" }.joined(separator: ", "))
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
