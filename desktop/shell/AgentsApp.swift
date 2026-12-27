#if !canImport(Darwin)
import AppKit
import CraCore
import CraEngine
import Foundation
import Observation

// The rest of the Mac app as the agents' server (Services/MCPServer.swift, unchanged) knows it: the app, its windows and their
// pages, over the shell's own (Shared and Shell).

/// AppDelegate: every window's pages, by tab.
@MainActor
final class AppDelegate {
    struct Composition { let clock = LiveScheduler.shared }
    let composition = Composition()
    let shared: Shared
    init(_ shared: Shared) { self.shared = shared }
    var store: SidebarStore { shared.store }

    /// The windows with tabs, incognito ones too: the server leaves those out itself.
    var mainWindows: [MainWindowController] {
        shared.browsers.values.sorted { $0.window.uuidString < $1.window.uuidString }.map(\.agents)
    }

    func runtime(for id: UUID) -> TabRuntime? {
        guard let page = shared.pages[id], store.item(id) != nil else { return nil }
        let holder = shared.holders[id].flatMap { shared.windows[$0] } ?? shared.browsers.values.first
        (page.browser.wire.isIncognito, page.browser.wire.profilePath) = (holder?.incognito == true, store.profilePath(item: id))
        return TabRuntime(id, page.browser, asleep: shared.sleep.isAsleep(id), opener: shared.agentOpeners[id])
    }
    func quitForAgents() { shared.tellEngine("quit") }

    func makeHandoffLittleWindow(adopting browser: CraBrowser, handoff: AgentHandoffSession, space: UUID?) -> LittleWindowController {
        let window = LittleWindowController(shared, browser, handoff, space: space)
        shared.handoffs[browser.id] = window
        return window
    }
}

/// A tab's page, as it is now.
@MainActor
final class TabRuntime {
    let tabID: UUID, browser: CraBrowser, discarded: Bool
    private let opener: UUID?
    init(_ id: UUID, _ browser: CraBrowser, asleep: Bool, opener: UUID?) { (tabID, self.browser, discarded, self.opener) = (id, browser, asleep, opener) }

    /// The tab whose page opened this one, while that same page is there (Shared.agentOpeners forgets it with either).
    func liveOpener(in store: SidebarStore, runtime: (UUID) -> TabRuntime?) -> UUID? {
        guard let opener, let its = runtime(opener), !discarded, !its.discarded, !browser.isIncognito, !its.browser.isIncognito,
              store.profilePath(item: tabID) == store.profilePath(item: opener) else { return nil }
        return opener
    }
}

/// A window's own part.
@MainActor
final class MainWindowController {
    /// The Mac's looks when it is told to; here each state says anew whether a page glows (AgentsPills.glowing).
    struct AgentGlow { func look() {} }
    let agentGlow: AgentGlow? = nil
    /// What the server does to the window itself.
    @MainActor
    final class Window {
        unowned let shell: Shell
        init(_ shell: Shell) { self.shell = shell }
        let backingScaleFactor: CGFloat = 1
        func makeKeyAndOrderFront(_ sender: Any?) { shell.shared.bring(shell.window, from: shell) }
    }
    /// The sidebar's marks: observed, so a change is told to the interface.
    @Observable
    final class SidebarUI {
        var agentCards: [MCPAgentPresence.AgentCard] = []
        var agentNames: [UUID: String] = [:]
        var agentTabIDs: Set<UUID> = []
    }

    unowned let shell: Shell
    let sidebarUI = SidebarUI()
    let pills: AgentPills
    let window: Window?
    init(_ shell: Shell) { (self.shell, window, pills) = (shell, Window(shell), AgentPills(shell)) }

    var windowID: UUID { shell.window }
    var isIncognito: Bool { shell.incognito }
    var isStandalone: Bool { shell.store.isStandalone(window: shell.window) }
    var selectedTabID: UUID? { shell.store.selectedTabID(window: shell.window) }
    var browsers: MainWindowController { self }
    var visibleTabIDs: [UUID] { selectedTabID.map(shell.store.paneTabIDs) ?? [] }
    var agentMovesTheFront = false

    func runtime(for id: UUID) -> TabRuntime? { shell.shared.holders[id] ?? shell.store.lastNormalWindowID == windowID ? app.runtime(for: id) : nil }
    private var app: AppDelegate { shell.shared.agentsApp }

    /// The tab's page, made now when it has none; `loadInitialURL` false: with nothing in it yet.
    @discardableResult
    func ensureRuntime(for id: UUID, loadInitialURL: Bool = true) -> TabRuntime? {
        let shared = shell.shared
        guard let url = shell.store.item(id)?.tab?.url else { return nil }
        if shared.pages[id] == nil {
            let page = StyledPage(id: id, url: loadInitialURL ? url : "")
            (page.browser.wire.hasCommittedLoad, page.browser.wire.isLoading) = (false, loadInitialURL)
            shared.pages[id] = page
            shared.loadedTurns += 1
            if shared.holders[id] == nil { shared.holders[id] = windowID }
            // The engine finds the tab's profile in the state.
            shared.publish()
            shell.order("load", id: id, n: loadInitialURL ? nil : 1)
        }
        return app.runtime(for: id)
    }

    /// An agent works in the page: that is use, as the person looking at it.
    func touchedByAgent(_ id: UUID) {
        let shared = shell.shared
        guard shared.pages[id] != nil else { return }
        if shared.sleep.touched(id, now: shared.sleepNow) { shared.tellEngine("wakePage", id: id) }
    }
    func unload(_ id: UUID) { shell.within { shell.unload(id) } }
    func closeTab(_ id: UUID) { shell.within { shell.closeNow(id) } }
    func closeSplitPane(_ id: UUID) { shell.within { shell.store.isPinned(id) ? shell.closePane(id) : shell.closeNow(id) } }
}

/// The Mac's screens are not asked for here: a windowless page has the viewport Chromium gives it.
extension CraBrowser {
    struct View { let window: MainWindowController.Window? }
    var containerView: View { View(window: nil) }
    var hostWindow: MainWindowController.Window? { nil }
}

/// Foundation has none here: "Claude Code, Cursor and Codex".
final class ListFormatter {
    var locale = Locale(identifier: "en")
    /// In Cra's language, which is the only one asked for.
    func string(from names: [String]) -> String? { Self.join(names, L10n.desktop(" and ")) }
    /// For agents, in English.
    static func localizedString(byJoining names: [String]) -> String { join(names, " and ") }
    private static func join(_ names: [String], _ last: String) -> String {
        names.count < 2 ? names.first ?? "" : names.dropLast().joined(separator: ", ") + last + names[names.count - 1]
    }
}

/// Cra's dialog over a window.
@MainActor
final class AppDialog {
    private let dialog: DesktopDialog
    private weak var over: Shell?
    private var answer: ((NSApplication.ModalResponse) -> Void)?
    init(title: String, message: String, actions: [DialogAction]) { dialog = DesktopDialog(title: title, message: message, actions: actions, holds: AgentAsk.holds) }

    func present(over window: MainWindowController.Window, completion: @escaping (NSApplication.ModalResponse) -> Void) {
        (over, answer) = (window.shell, completion)
        show()
    }
    /// Once the sheet that is up goes.
    private func show() {
        guard answer != nil else { return }
        guard let shell = over, shell.shared.windows[shell.window] === shell else { return done(.abort) }
        if shell.ask(dialog, answer: { [weak self] n, _ in self?.done(n.map { NSApplication.ModalResponse(rawValue: 1000 + $0) } ?? .abort) }) { return }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            self?.show()
        }
    }
    private func done(_ response: NSApplication.ModalResponse) {
        let told = answer
        answer = nil
        told?(response)
    }
    func select(_ n: Int) { over?.answer(n) }
    /// With no window there is nobody to ask: it asks again next time.
    func runModal(over window: MainWindowController.Window?) -> NSApplication.ModalResponse { .abort }
}

/// A tool that asks while the person types isn't let in by the key they were about to press.
enum AgentAsk { static let holds: TimeInterval = 0.6 }

extension NSApplication {
    struct ModalResponse: Equatable {
        let rawValue: Int
        static let abort = Self(rawValue: -1001), alertFirstButtonReturn = Self(rawValue: 1000)
    }
    enum Attention { case criticalRequest }
    struct Sheet { let attachedSheet: Bool? }
    /// Each window comes to the front by itself (Window.makeKeyAndOrderFront).
    func activate(ignoringOtherApps: Bool) {}
    func requestUserAttention(_ kind: Attention) {}
    var modalWindow: Bool? { nil }
    var windows: [Sheet] { (Shared.running?.windows.values).map { $0.map { Sheet(attachedSheet: $0.asking == nil ? nil : true) } } ?? [] }
}

/// Claude Code's native messaging host is linked by the Mac app; Chromium on Windows and Linux finds such hosts by itself, where
/// their makers put them, and only for an extension the person installed.
enum NativeMessagingHosts {
    static func setProfileAccess(_ access: Any?) {}
    static func relink(into folder: URL, clock: any Scheduler) {}
}

@MainActor
final class DownloadHistory {
    static let shared = DownloadHistory()
    var hasRunningDownloads: Bool { (Shared.running.map { $0.downloads.live + $0.incognitoDownloads.live } ?? []).contains { $0.running } }
}

/// Settings ▸ AI ▸ Agents ▸ Allow local agents to control Yor, saved in the data folder: the program agents start (yor-mcp) reads
/// it there, and a copy on another folder has its own.
enum AgentsSwitch {
    static func file(in folder: URL) -> URL { folder.appendingPathComponent("agents-allowed") }
    static func isOn(in folder: URL) -> Bool { (try? Data(contentsOf: file(in: folder))) == Data("1".utf8) }
    static func set(_ on: Bool, in folder: URL) { try? Data((on ? "1" : "0").utf8).write(to: file(in: folder), options: .atomic) }
}

extension Shell {
    /// Its part for agents (MCPServer).
    var agents: MainWindowController {
        if let agentsMade { return agentsMade }
        let made = MainWindowController(self)
        agentsMade = made
        return made
    }
}
#endif
