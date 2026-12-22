import CraCore
import Foundation

/// Help ▸ Troubleshooting and About's version (AppDelegate.appInfo, Diagnostics).
extension Shared {
    var diagnostics: DesktopDiagnostics { .init(version: updates.version?.description, engine: engineVersion) }
}

extension Shell {
    /// A zip to attach to a report: Cra's own logs, its settings and the pages on screen by their sites. No crash report is in
    /// it: Chromium's hold pieces of memory, so of pages.
    func exportDiagnostics() {
        let process = ProcessInfo.processInfo, now = Date(), folder = DesktopDiagnostics.folder(now)
        CraLog.note("diagnostics export started")
        let facts = DesktopDiagnostics.Facts(
            memory: process.physicalMemory, cores: process.activeProcessorCount, program: process.arguments.first ?? "", minutes: Int(now.timeIntervalSince(shared.started) / 60),
            spaces: store.spaces.count, profiles: store.profiles.count, tabs: store.allTabs().count, extensions: extensions.reports.map { "\($0.name) [\($0.id)]" })
        let pages = shared.windows.values.sorted { $0.window.uuidString < $1.window.uuidString }.map { shell in
            (shell.split?.ids ?? shell.shownPage.map { [$0] } ?? []).map { id in
                DesktopDiagnostics.Page(id: id, host: shell.incognito ? nil : CraLog.host(store.item(id)?.tab?.url ?? ""), loading: shared.pageNavs[id]?.loading == true)
            }
        }
        CraLog.flush()
        var files = [(name: "summary.txt", text: shared.diagnostics.summary(facts, settings: store.settings)), (name: "pages.txt", text: DesktopDiagnostics.pages(pages))]
        for url in [CraLog.file, CraLog.previousFile] {
            if let data = try? Data(contentsOf: url) { files.append((url.lastPathComponent, String(decoding: data, as: UTF8.self))) }
        }
        if let perf = shared.performance.file { files.append(("perf.json", perf)) }
        var sites: [String]?
        if store.settings.perfHidesSiteNames {
            let urls = store.allTabs().compactMap { $0.tab?.url } + store.history.values.map(\.url) + store.archive.compactMap { $0.item.tab?.url }
            sites = Array(CraLog.sitesSeen) + urls.compactMap(SiteNames.siteHost)
        }
        let zip = DesktopDiagnostics.zip(files, in: folder, home: NSHomeDirectory(), hiding: sites)
        // A test's, in place of the dialog.
        if process.environment["CRA_TEST_EXPORT_DATA"] == "1" {
            try? zip.write(to: AppPaths.file("diagnostics.zip"))
            return
        }
        shared.order("saveFile", text: zip.base64EncodedString(), title: folder + ".zip", n: 3, in: window)
    }
}
