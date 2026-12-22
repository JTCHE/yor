import CraCore
import Foundation

/// The computer around Cra, as the engine tells of it (global_keys.cc, system_watch.cc): the Little Window's shortcut in every
/// application (GlobalHotkey on the Mac) and Power saving mode (PowerSource).
extension Shared {
    func startSystem() {
        watch({ shared in
            DesktopGlobalKey.key(shared.bindings.action(DesktopGlobalKey.action)?.shortcuts ?? [], enabled: shared.store.settings.littleWindowShortcutEverywhere)?.number ?? 0
        }, last: 0) { [weak self] number in
            guard let self else { return }
            if globalKey != nil { globalKey = nil }
            tellEngine("globalKey", title: L10n.tr("Open Little Window"), n: number)
        }
        watch({ PowerSaving.allCases.firstIndex(of: $0.store.settings.powerSaving) ?? 0 }) { [weak self] n in self?.tellEngine("powerSaving", n: n) }
        watch({ $0.store.settings.openLinksInForeground }) { [weak self] on in self?.tellEngine("linksInFront", n: on ? 1 : 0) }
        watch({ $0.store.settings.perfRecording }) { [weak self] on in if let self { performance.start(on, self) } }
        watch({ DownloadBadge($0.downloads.live + $0.incognitoDownloads.live) }) { [weak self] now in
            self?.tellEngine("downloads", text: String(Double(now.hundredths) / 100), title: now.aloud, n: now.count)
        }
        watch({ shared in
            shared.store.orderedSpaces.filter { !shared.store.isIncognito(space: $0.id) && !shared.store.isStandalone(space: $0.id) }.map { LaunchSpace(id: $0.id, title: $0.title) }
        }) { [weak self] in self?.offer(spaces: $0.map { ($0.id, $0.title) }) }
    }

    private struct LaunchSpace: Equatable { var id: UUID; var title: String }

    /// On the menu of Yor's icon.
    private func offer(spaces: [(id: UUID, title: String)]) {
        #if os(Windows)
        guard let rows = try? encoder.encode(DesktopLauncher.jumpList(spaces)) else { return }
        tellEngine("jumpList", text: String(decoding: rows, as: UTF8.self))
        #else
        let set = ProcessInfo.processInfo.environment, path = { (name: String) in set[name].flatMap { $0.hasPrefix("/") ? $0 : nil } }
        // A test's copy leaves the person's menu alone, unless the test has one of its own.
        guard set["CRA_DATA_DIR"] == nil || set["CRA_LAUNCHER_FOLDER"] != nil, let program = try? FileManager.default.destinationOfSymbolicLink(atPath: "/proc/self/exe") else { return }
        let folder = set["CRA_LAUNCHER_FOLDER"] ?? URL(fileURLWithPath: program).deletingLastPathComponent().path
        let name = "applications/" + (set["CHROME_DESKTOP"] ?? "yor.desktop")
        let own = URL(fileURLWithPath: path("XDG_DATA_HOME") ?? NSHomeDirectory() + "/.local/share").appendingPathComponent(name)
        let system = (set["XDG_DATA_DIRS"].flatMap { $0.isEmpty ? nil : $0 } ?? "/usr/local/share:/usr/share").split(separator: ":").lazy
            .compactMap { try? String(contentsOfFile: "\($0)/\(name)", encoding: .utf8) }.first
        do {
            switch DesktopLauncher.change(own: try? String(contentsOf: own, encoding: .utf8), system: system, folder: folder, spaces: spaces) {
            case .none: break
            case .write(let entry):
                try FileManager.default.createDirectory(at: own.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(entry.utf8).write(to: own, options: .atomic)
            case .remove: try FileManager.default.removeItem(at: own)
            }
        } catch { print("the icon's menu: \(error)") }
        #endif
    }

    /// The menu of Yor's icon asks: a Little Window, or the space `text`. False with no window of Yor's to do it from: the engine opens
    /// one, or is about to as it starts, and that one does it.
    func launched(_ command: ShellCommand) -> Bool {
        guard let source = windows[store.lastNormalWindowID] ?? windows.values.first(where: { $0.little == nil && !$0.incognito }) else {
            launchAsked = command
            return false
        }
        launchAsked = nil
        switch command.title {
        case "little": openLittle(nil, from: source)
        case "space":
            guard let id = command.text.flatMap(UUID.init), store.space(id) != nil else {
                // Deleted since the menu was made.
                bring(source.window, from: source)
                return true
            }
            let window = browserWindow(for: id)
            store.focusSpace(id, window: window)
            store.activeWindowID = window
            bring(window, from: source)
        default: return false
        }
        return true
    }

    /// From the engine: `title` and what it is now.
    func system(_ command: ShellCommand) -> Bool {
        switch command.title {
        case "globalKey":
            guard let answer = command.text.flatMap(DesktopGlobalKey.Answer.init) else { return false }
            globalKey = answer
        case "power":
            guard let on = command.on else { return false }
            if savesPower != on { savesPower = on }
        case "stall":
            guard let ms = command.n else { return false }
            performance.stalled(ms, self)
        case "perf":
            guard let sample = command.text.flatMap(DesktopPerformance.Sample.init) else { return false }
            performance.sampled(sample, self)
        case "idle":
            guard let seconds = command.n else { return false }
            updates.idle(seconds, apps: command.on == true, self)
        default: return false
        }
        return true
    }

    /// AppDelegate.autoUpdateBlocker, and the pages that play or record: why Cra doesn't restart by itself now.
    var staysOpen: String? {
        if (downloads.live + incognitoDownloads.live).contains(where: { $0.running }) { return "a download is in progress" }
        if windows.values.contains(where: { $0.asking != nil }) || !pageAsks.isEmpty { return "a dialog is open" }
        if windows.values.contains(where: { $0.little != nil }) { return "a Little Window is open" }
        // An incognito window would not come back.
        if windows.values.contains(where: \.incognito) { return "an incognito window is open" }
        if pictures.inside != nil { return "Picture in Picture is playing" }
        if windows.values.contains(where: { $0.importFlow != nil }) { return "the import is open" }
        return audible.isEmpty && capturing.isEmpty ? nil : "a page is playing media"
    }
}

extension Shell {
    /// The window of the application in front that has the keys.
    var inFront: Bool { shared.inFront && store.activeWindowID == window }
}
