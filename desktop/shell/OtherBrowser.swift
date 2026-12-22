import CraCore
import Foundation

/// "Try It for a Week" (HomeDefaultBrowser): the browser the links went to before Cra, and going back to it.
enum OtherBrowser {
    #if os(Linux)
    /// A test's own.
    private static var tool: String { ProcessInfo.processInfo.environment["CRA_TEST_XDG_SETTINGS"] ?? "xdg-settings" }

    private static func ask(_ arguments: String...) -> String? {
        let run = Process(), out = Pipe()
        run.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        run.arguments = [tool] + arguments
        (run.standardOutput, run.standardError) = (out, FileHandle.nullDevice)
        guard (try? run.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        run.waitUntilExit()
        return run.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
    }

    static func current() -> String? { ask("get", "default-web-browser").flatMap { DesktopOtherBrowser.entry(answered: $0, own: "cra.desktop") } }

    static func name(of entry: String) -> String? {
        DesktopOtherBrowser.places(of: entry, home: NSHomeDirectory(), environment: ProcessInfo.processInfo.environment)
            .lazy.compactMap { try? String(contentsOfFile: $0, encoding: .utf8) }.first.flatMap(DesktopOtherBrowser.name(inEntry:))
    }

    /// Whether the links go to it again.
    static func restore(_ entry: String) -> Bool { ask("set", "default-web-browser", entry) != nil }
    #else
    static func current() -> String? { Registry.string(DesktopOtherBrowser.choiceKey, DesktopOtherBrowser.choiceValue) }
    static func name(of progID: String) -> String? { DesktopOtherBrowser.name(progID: progID) }
    /// Windows lets no program do that: the person does, in its settings.
    static func restore(_ progID: String) -> Bool { false }
    #endif
}

extension Shell {
    /// The week starts once Cra has the links; a refusal leaves things as they were.
    func tryAsDefault() {
        commandBar.close()
        Task { @MainActor [shared] in
            shared.browserBefore = await Task.detached(priority: .userInitiated) { OtherBrowser.current() }.value
            shared.triesDefault = true
            shared.tellEngine("defaultBrowser", n: 1)
        }
    }

    /// The engine said whether Cra has the links, `asked`: after "Set as Default" or "Try It".
    func startTrial(isDefault: Bool) {
        guard shared.triesDefault, isDefault else { return }
        shared.triesDefault = false
        store.settings.homePage.defaultBrowserTrial = DefaultBrowserTrial(started: Date(), previousApp: shared.browserBefore)
    }

    func switchBack() {
        let previous = store.settings.homePage.defaultBrowserTrial?.previousApp
        store.settings.homePage.defaultBrowserTrial = nil
        store.settings.homePage.defaultBrowserSnoozedUntil = HomeDefaultBrowser.snooze(from: Date())
        Task { @MainActor [shared] in
            let back = await Task.detached(priority: .userInitiated) { previous.map(OtherBrowser.restore) ?? false }.value
            // 2: the system's own page for it.
            shared.tellEngine("defaultBrowser", n: back ? 0 : 2)
        }
    }
}
